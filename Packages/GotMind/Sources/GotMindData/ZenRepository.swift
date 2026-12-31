import Foundation
import Observation
import SwiftData
import GotMindModel

/// SwiftData entity for a finished Zen session.
@Model
final class ZenSessionRecord {
    @Attribute(.unique) var id: UUID
    var activityRawValue: String
    var title: String
    var date: Date
    var duration: Double

    init(_ session: ZenSession) {
        id = session.id
        activityRawValue = session.activity.rawValue
        title = session.title
        date = session.date
        duration = session.duration
    }

    var session: ZenSession? {
        CalmActivity(rawValue: activityRawValue).map {
            ZenSession(id: id, activity: $0, title: title, date: date, duration: duration)
        }
    }
}

/// Zen practice history, newest first. Stays on the device.
@MainActor
@Observable
public final class ZenRepository {
    public private(set) var sessions: [ZenSession] = []
    /// A storage failure to tell the person about. The UI clears it once it's been shown.
    public var problem: StorageProblem?

    private let context: ModelContext

    public init(store: GotMindStore) {
        context = ModelContext(store.container)
        if store.isTemporary { problem = .couldNotOpen }
        reload()
    }

    /// A repository with its own store. Use `true` for previews and tests.
    public convenience init(inMemory: Bool = false) {
        self.init(store: GotMindStore(inMemory: inMemory))
    }

    public static func preview() -> ZenRepository {
        let repository = ZenRepository(inMemory: true)
        let day: TimeInterval = 86_400
        repository.record(ZenSession(activity: .meditation, title: "A Moment of Calm", date: .now.addingTimeInterval(-3_600), duration: 300))
        repository.record(ZenSession(activity: .breathing, title: "Relaxing", date: .now.addingTimeInterval(-day), duration: 180))
        repository.record(ZenSession(activity: .quietTime, title: "Quiet Time", date: .now.addingTimeInterval(-2 * day), duration: 600))
        repository.record(ZenSession(activity: .mindfulness, title: "5-4-3-2-1", date: .now.addingTimeInterval(-4 * day), duration: 150))
        return repository
    }

    public var stats: ZenStats { ZenStats(sessions: sessions) }

    /// Saves a session, unless it was too short to count.
    public func record(_ session: ZenSession) {
        guard session.duration >= ZenSession.minimumDuration else { return }
        context.insert(ZenSessionRecord(session))
        save()
    }

    public func delete(_ session: ZenSession) {
        let id = session.id
        do {
            try context.delete(model: ZenSessionRecord.self, where: #Predicate { $0.id == id })
        } catch {
            report(.couldNotSave)
        }
        save()
    }

    public func deleteAll() {
        do {
            try context.delete(model: ZenSessionRecord.self)
        } catch {
            report(.couldNotSave)
        }
        save()
    }

    private func save() {
        do {
            try context.save()
        } catch {
            report(.couldNotSave)
        }
        reload()
    }

    /// Records a problem without hiding an unshown `couldNotOpen`, which matters more.
    private func report(_ new: StorageProblem) {
        if problem != .couldNotOpen { problem = new }
    }

    private func reload() {
        let descriptor = FetchDescriptor<ZenSessionRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        do {
            sessions = try context.fetch(descriptor).compactMap(\.session)
        } catch {
            report(.couldNotOpen)
        }
    }
}
