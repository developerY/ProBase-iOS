import Foundation
import Observation
import SwiftData
import KoColorModel

@Model
final class ItemRecord {
    @Attribute(.unique) var id: UUID
    var name: String
    var brand: String
    var groupRaw: String
    var colorHex: String?
    var notes: String
    var added: Date
    var opened: Date?
    var paoMonths: Int?
    var bestBefore: Date?
    /// Decimal as a string, so no precision is lost.
    var priceText: String?
    var uses: Int
    /// Photos can be large, so SwiftData keeps them in files next to the store.
    @Attribute(.externalStorage) var photo: Data?
    var hasPhoto: Bool
    /// Added in v1.0 for catalog products; optional, so existing stores migrate automatically.
    var catalogID: String?

    init(_ item: VanityItem) {
        id = item.id
        name = ""
        brand = ""
        groupRaw = item.group.rawValue
        notes = ""
        added = item.added
        uses = 0
        hasPhoto = false
        update(from: item)
    }

    func update(from item: VanityItem) {
        name = item.name
        brand = item.brand
        groupRaw = item.group.rawValue
        colorHex = item.color?.hex
        notes = item.notes
        opened = item.opened
        paoMonths = item.paoMonths
        bestBefore = item.bestBefore
        priceText = item.price.map { "\($0)" }
        uses = item.uses
        catalogID = item.catalogID
    }

    var item: VanityItem {
        VanityItem(id: id, name: name, brand: brand, group: ItemGroup(rawValue: groupRaw) ?? .accessories,
                   color: colorHex.flatMap(RGBColor.init(hex:)), notes: notes, added: added, opened: opened,
                   paoMonths: paoMonths, bestBefore: bestBefore,
                   price: priceText.flatMap { Decimal(string: $0, locale: Locale(identifier: "en_US_POSIX")) },
                   uses: uses, hasPhoto: hasPhoto, catalogID: catalogID)
    }
}

/// The whole collection, for every screen. Features depend on this type, never on SwiftData
/// directly. Everything stays on the device.
@MainActor
@Observable
public final class VanityStore {
    /// Newest first.
    public private(set) var items: [VanityItem] = []
    public private(set) var lastError: String?

    private let context: ModelContext

    /// - Parameter inMemory: Use `true` for previews and tests.
    public init(inMemory: Bool = false) {
        let schema = Schema([ItemRecord.self])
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

    public func item(id: VanityItem.ID) -> VanityItem? {
        items.first { $0.id == id }
    }

    /// Adds the item, or updates it if one with the same ID exists. Photos are saved separately.
    public func save(_ item: VanityItem) {
        if let existing = record(id: item.id) {
            existing.update(from: item)
        } else {
            context.insert(ItemRecord(item))
        }
        persist()
    }

    public func delete(_ item: VanityItem) {
        if let record = record(id: item.id) { context.delete(record) }
        persist()
    }

    /// Counts one use, and starts the opened clock on first use.
    public func use(_ item: VanityItem, on date: Date = .now) {
        guard let record = record(id: item.id) else { return }
        record.uses += 1
        if record.opened == nil, !(ItemGroup(rawValue: record.groupRaw)?.isWardrobe ?? true) {
            record.opened = date
        }
        persist()
    }

    /// Sets or clears an item's photo (JPEG).
    public func setPhoto(_ data: Data?, for itemID: VanityItem.ID) {
        guard let record = record(id: itemID) else { return }
        record.photo = data
        record.hasPhoto = data != nil
        persist()
    }

    /// The photo's JPEG, read from disk on demand.
    public func photo(for itemID: VanityItem.ID) -> Data? {
        record(id: itemID)?.photo
    }

    public func deleteAll() {
        do {
            try context.delete(model: ItemRecord.self)
        } catch {
            lastError = error.localizedDescription
        }
        persist()
    }

    private func record(id: UUID) -> ItemRecord? {
        try? context.fetch(FetchDescriptor<ItemRecord>(predicate: #Predicate { $0.id == id })).first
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
            var descriptor = FetchDescriptor<ItemRecord>(sortBy: [SortDescriptor(\.added, order: .reverse)])
            // Everything but the photo, which stays on disk until a view asks for it.
            descriptor.propertiesToFetch = [\.id, \.name, \.brand, \.groupRaw, \.colorHex, \.notes, \.added, \.opened,
                                            \.paoMonths, \.bestBefore, \.priceText, \.uses, \.hasPhoto, \.catalogID]
            items = try context.fetch(descriptor).map(\.item)
        } catch {
            lastError = error.localizedDescription
        }
    }
}

extension VanityStore {
    /// A store with a small sample collection, for previews.
    public static func preview() -> VanityStore {
        let store = VanityStore(inMemory: true)
        let calendar = Calendar.current
        let samples: [VanityItem] = [
            VanityItem(name: "Velvet Matte Lipstick", brand: "Rouge Co.", group: .lips, color: RGBColor(hex: "#A50F2D"),
                       opened: calendar.date(byAdding: .month, value: -11, to: .now), paoMonths: 12, price: 24, uses: 40),
            VanityItem(name: "Everyday Mascara", brand: "Lash Lab", group: .eyes, color: RGBColor(hex: "#111111"),
                       opened: calendar.date(byAdding: .month, value: -7, to: .now), paoMonths: 6, price: 18, uses: 90),
            VanityItem(name: "Peach Blush", group: .cheeks, color: RGBColor(hex: "#F6B88E"), paoMonths: 24),
            VanityItem(name: "Olive Linen Dress", group: .dresses, color: RGBColor(hex: "#6B7033"), price: 85, uses: 6),
            VanityItem(name: "Navy Blazer", group: .outerwear, color: RGBColor(hex: "#1F2A44"), price: 140, uses: 22),
            VanityItem(name: "Camel Loafers", group: .shoes, color: RGBColor(hex: "#B98A55")),
            VanityItem(name: "Terracotta Scarf", group: .accessories, color: RGBColor(hex: "#C46A4A")),
        ]
        for (index, item) in samples.enumerated() {
            var item = item
            item.added = .now.addingTimeInterval(Double(-index * 3600))
            store.save(item)
        }
        return store
    }
}
