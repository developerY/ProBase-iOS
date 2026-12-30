import Foundation
import Observation
import SwiftData
import JournalModel

@Model
final class EntryRecord {
    @Attribute(.unique) var id: UUID
    var title: String
    var body: String
    var date: Date
    var moodRaw: String?
    @Relationship(deleteRule: .cascade, inverse: \PhotoRecord.entry) var photos: [PhotoRecord] = []

    init(_ entry: JournalEntry) {
        id = entry.id
        title = entry.title
        body = entry.body
        date = entry.date
        moodRaw = entry.mood?.rawValue
    }

    func update(from entry: JournalEntry, in context: ModelContext) {
        title = entry.title
        body = entry.body
        date = entry.date
        moodRaw = entry.mood?.rawValue
        // Keep photos that are still attached, drop the rest, add new ones in order.
        let keep = Set(entry.photos.map(\.id))
        for photo in photos where !keep.contains(photo.id) {
            context.delete(photo)
        }
        let existing = Set(photos.filter { keep.contains($0.id) }.map(\.id))
        for (index, photo) in entry.photos.enumerated() {
            if existing.contains(photo.id) {
                photos.first { $0.id == photo.id }?.order = index
            } else {
                let record = PhotoRecord(photo, order: index)
                context.insert(record)
                record.entry = self
            }
        }
    }

    var entry: JournalEntry {
        JournalEntry(id: id, title: title, body: body, date: date, mood: moodRaw.flatMap(Mood.init),
                     photos: photos.sorted { $0.order < $1.order }.map { JournalPhoto(id: $0.id, data: $0.data) })
    }
}

@Model
final class PhotoRecord {
    @Attribute(.unique) var id: UUID
    /// Photos can be large, so SwiftData keeps them in files next to the store.
    @Attribute(.externalStorage) var data: Data
    var order: Int
    var entry: EntryRecord?

    init(_ photo: JournalPhoto, order: Int) {
        id = photo.id
        data = photo.data
        self.order = order
    }
}

/// Every journal entry, for every screen. Features depend on this type, never on SwiftData
/// directly. Entries stay on the device.
@MainActor
@Observable
public final class JournalStore {
    /// Newest first.
    public private(set) var entries: [JournalEntry] = []
    public private(set) var lastError: String?

    private let context: ModelContext

    /// - Parameter inMemory: Use `true` for previews and tests.
    public init(inMemory: Bool = false) {
        let schema = Schema([EntryRecord.self, PhotoRecord.self])
        do {
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory))
            context = ModelContext(container)
        } catch {
            // Fall back to memory so the app still launches; surface the problem to the UI.
            let fallback = try! ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            context = ModelContext(fallback)
            lastError = error.localizedDescription
        }
        reload()
    }

    public func entry(id: JournalEntry.ID) -> JournalEntry? {
        entries.first { $0.id == id }
    }

    /// Adds the entry, or updates it if one with the same ID exists. Empty entries are not saved.
    public func save(_ entry: JournalEntry) {
        guard !entry.isEmpty else { return }
        let id = entry.id
        if let existing = try? context.fetch(FetchDescriptor<EntryRecord>(predicate: #Predicate { $0.id == id })).first {
            existing.update(from: entry, in: context)
        } else {
            let record = EntryRecord(entry)
            context.insert(record)
            record.update(from: entry, in: context)
        }
        persist()
    }

    public func delete(_ entry: JournalEntry) {
        let id = entry.id
        if let record = try? context.fetch(FetchDescriptor<EntryRecord>(predicate: #Predicate { $0.id == id })).first {
            context.delete(record)
        }
        persist()
    }

    public func deleteAll() {
        do {
            try context.delete(model: PhotoRecord.self)
            try context.delete(model: EntryRecord.self)
        } catch {
            lastError = error.localizedDescription
        }
        persist()
    }

    private func persist() {
        do {
            try context.save()
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
        reload()
    }

    private func reload() {
        do {
            let records = try context.fetch(FetchDescriptor<EntryRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)]))
            entries = records.map(\.entry)
        } catch {
            lastError = error.localizedDescription
        }
    }
}

extension JournalStore {
    /// A store with a few sample entries, for previews.
    public static func preview() -> JournalStore {
        let store = JournalStore(inMemory: true)
        let calendar = Calendar.current
        let samples: [(Int, String, String, Mood?)] = [
            (0, "Morning walk", "Fog over the bay, then sun by nine. Coffee tasted better than usual.", .great),
            (-1, "", "Long day at work. Glad it's over.\nCooked pasta and watched the rain.", .okay),
            (-4, "Weekend plans", "Thinking about a hike on Saturday if the weather holds.", .good),
            (-365, "A year ago", "First entry in the new journal.", .good),
        ]
        for (days, title, body, mood) in samples {
            let date = calendar.date(byAdding: .day, value: days, to: .now) ?? .now
            store.save(JournalEntry(title: title, body: body, date: date, mood: mood))
        }
        return store
    }
}
