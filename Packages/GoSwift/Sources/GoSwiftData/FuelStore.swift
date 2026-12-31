import Foundation
import HealthKit
import Observation
import SwiftData
import GoSwiftModel

@Model
final class IntakeRecord {
    @Attribute(.unique) var id: UUID
    var kindRaw: String
    var amount: Double
    var date: Date
    var source: String

    init(_ intake: Intake) {
        id = intake.id
        kindRaw = intake.kind.rawValue
        amount = intake.amount
        date = intake.date
        source = intake.source
    }

    var intake: Intake {
        Intake(id: id, kind: IntakeKind(rawValue: kindRaw) ?? .water, amount: amount, date: date, source: source)
    }
}

/// Writes logged water and caffeine to Apple Health, and removes them again on delete.
/// Each sample carries the intake's ID as its sync identifier, so it can be found later.
public protocol HealthSyncing: Sendable {
    func requestAccess() async throws
    func save(_ intake: Intake) async throws
    func delete(_ intakeIDs: [UUID]) async throws
}

/// Apple Health write access for water and caffeine is turned off.
public struct HealthAccessDenied: LocalizedError {
    public var errorDescription: String? {
        String(localized: "GoSwift can't save to Apple Health. Turn on Caffeine and Water for GoSwift in the Health app under Sharing, Apps.")
    }
}

public final class AppleHealthSync: HealthSyncing {
    private let store = HKHealthStore()

    public static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    public init() {}

    private var types: Set<HKSampleType> {
        [HKQuantityType(.dietaryWater), HKQuantityType(.dietaryCaffeine)]
    }

    public func requestAccess() async throws {
        // Write only: GoSwift doesn't read anything from Apple Health.
        try await store.requestAuthorization(toShare: types, read: [])
        // Write permission is visible to the app. Sync only if at least one type was allowed;
        // "not determined" (for example after closing the sheet another way) counts as no.
        if !types.contains(where: { store.authorizationStatus(for: $0) == .sharingAuthorized }) {
            throw HealthAccessDenied()
        }
    }

    public func save(_ intake: Intake) async throws {
        let sample: HKQuantitySample
        let metadata: [String: Any] = [
            HKMetadataKeySyncIdentifier: intake.id.uuidString,
            HKMetadataKeySyncVersion: 1,
            HKMetadataKeyFoodType: intake.source,
        ]
        switch intake.kind {
        case .water:
            sample = HKQuantitySample(type: HKQuantityType(.dietaryWater),
                                      quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: intake.amount),
                                      start: intake.date, end: intake.date, metadata: metadata)
        case .caffeine:
            sample = HKQuantitySample(type: HKQuantityType(.dietaryCaffeine),
                                      quantity: HKQuantity(unit: .gramUnit(with: .milli), doubleValue: intake.amount),
                                      start: intake.date, end: intake.date, metadata: metadata)
        }
        try await store.save(sample)
    }

    public func delete(_ intakeIDs: [UUID]) async throws {
        guard !intakeIDs.isEmpty else { return }
        let predicate = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier,
                                                    allowedValues: intakeIDs.map(\.uuidString))
        for type in types {
            _ = try await store.deleteObjects(of: type, predicate: predicate)
        }
    }
}

/// Every logged drink, for every screen. Features depend on this type, never on SwiftData or
/// HealthKit directly. The log stays on the device; Apple Health gets a copy only if you turn it on.
@MainActor
@Observable
public final class FuelStore {
    /// Newest first.
    public private(set) var intakes: [Intake] = []
    /// A storage failure to tell the person about. The UI clears it once it's been shown.
    public var problem: StorageProblem?
    /// `true` when the saved log couldn't be opened, so nothing new is kept after GoSwift closes.
    /// The saved log isn't touched.
    public private(set) var isTemporary = false
    /// The last Apple Health problem, shown in Settings.
    public private(set) var healthError: String?

    /// Set to sync with Apple Health; `nil` keeps everything in the app.
    public var health: (any HealthSyncing)?

    private let context: ModelContext

    /// - Parameters:
    ///   - inMemory: Use `true` for previews and tests.
    ///   - storeURL: Where to keep the log. `nil` uses the default location; tests pass their own.
    public init(inMemory: Bool = false, storeURL: URL? = nil) {
        let schema = Schema([IntakeRecord.self])
        let configuration = if let storeURL, !inMemory {
            ModelConfiguration(url: storeURL)
        } else {
            ModelConfiguration(isStoredInMemoryOnly: inMemory)
        }
        do {
            let container = try ModelContainer(for: schema, configurations: configuration)
            context = ModelContext(container)
        } catch {
            // Keep the app usable with an in-memory store, and tell the person. An in-memory
            // container has no file to fail on.
            let fallback = try! ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            context = ModelContext(fallback)
            isTemporary = true
            problem = .couldNotOpen
        }
        reload()
    }

    public func log(_ intake: Intake) {
        guard intake.amount > 0 else { return }
        context.insert(IntakeRecord(intake))
        persist()
        if let health {
            Task { await report { try await health.save(intake) } }
        }
    }

    public func delete(_ intake: Intake) {
        let id = intake.id
        do {
            try context.delete(model: IntakeRecord.self, where: #Predicate { $0.id == id })
        } catch {
            report(.couldNotSave)
        }
        persist()
        if let health {
            Task { await report { try await health.delete([id]) } }
        }
    }

    /// Deletes the whole log, and its copies in Apple Health if syncing is on.
    public func deleteAll() {
        let ids = intakes.map(\.id)
        do {
            try context.delete(model: IntakeRecord.self)
        } catch {
            report(.couldNotSave)
        }
        persist()
        if let health {
            Task { await report { try await health.delete(ids) } }
        }
    }

    public func intakes(on day: Date, calendar: Calendar = .current) -> [Intake] {
        intakes.filter { calendar.isDate($0.date, inSameDayAs: day) }
    }

    private func report(_ work: () async throws -> Void) async {
        do {
            try await work()
            healthError = nil
        } catch {
            healthError = error.localizedDescription
        }
    }

    private func persist() {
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
        do {
            intakes = try context.fetch(FetchDescriptor<IntakeRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])).map(\.intake)
        } catch {
            report(.couldNotOpen)
        }
    }
}

extension FuelStore {
    /// A realistic week for screenshots: morning coffee, an afternoon tea or cola, and water
    /// through the day. Today has a morning's drinks up to `now`.
    public static func sample(now: Date = .now, calendar: Calendar = .current) -> FuelStore {
        let store = FuelStore(inMemory: true)
        func at(_ dayOffset: Int, _ hour: Int, _ minute: Int = 0) -> Date? {
            guard let day = calendar.date(byAdding: .day, value: -dayOffset, to: now) else { return nil }
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
        }
        let week: [(Int, Int, Double, IntakeKind, String)] = [
            // (hour, minute, amount, kind, source) for a typical past day
            (7, 30, 95, .caffeine, String(localized: "Brewed Coffee")),
            (8, 0, 500, .water, String(localized: "Water")),
            (10, 30, 63, .caffeine, String(localized: "Espresso")),
            (12, 15, 500, .water, String(localized: "Water")),
            (14, 0, 47, .caffeine, String(localized: "Black Tea")),
            (15, 30, 750, .water, String(localized: "Water")),
            (19, 0, 250, .water, String(localized: "Water")),
        ]
        for dayOffset in 1...6 {
            for (index, entry) in week.enumerated() {
                // Vary the days: one with a cold brew and a strong afternoon tea, and less water
                // every other day.
                var amount = entry.2
                if dayOffset == 3, index == 0 { amount = 200 }
                if dayOffset == 3, index == 4 { amount = 126 }
                if dayOffset.isMultiple(of: 2), entry.3 == .water { amount *= 0.7 }
                if let date = at(dayOffset, entry.0, entry.1) {
                    store.log(Intake(kind: entry.3, amount: amount, date: date, source: dayOffset == 3 && index == 0 ? String(localized: "Cold Brew") : entry.4))
                }
            }
        }
        let today: [(Int, Int, Double, IntakeKind, String)] = [
            (7, 15, 126, .caffeine, String(localized: "Double Espresso")),
            (7, 45, 500, .water, String(localized: "Water")),
            (10, 0, 77, .caffeine, String(localized: "Latte")),
            (11, 30, 500, .water, String(localized: "Water")),
            (13, 0, 28, .caffeine, String(localized: "Green Tea")),
        ]
        for entry in today {
            if let date = at(0, entry.0, entry.1), date <= now {
                store.log(Intake(kind: entry.3, amount: entry.2, date: date, source: entry.4))
            }
        }
        return store
    }

    /// A store with a morning's coffee and some water, for previews.
    public static func preview() -> FuelStore {
        let store = FuelStore(inMemory: true)
        let now = Date.now
        store.log(Intake(kind: .caffeine, amount: 126, date: now.addingTimeInterval(-5 * 3600), source: "Double Espresso"))
        store.log(Intake(kind: .caffeine, amount: 95, date: now.addingTimeInterval(-2 * 3600), source: "Brewed Coffee"))
        store.log(Intake(kind: .water, amount: 500, date: now.addingTimeInterval(-4 * 3600), source: "Water"))
        store.log(Intake(kind: .water, amount: 250, date: now.addingTimeInterval(-3600), source: "Water"))
        for day in 1...6 {
            let date = now.addingTimeInterval(Double(-day) * 86_400)
            store.log(Intake(kind: .caffeine, amount: Double(80 + day * 30), date: date, source: "Coffee"))
            store.log(Intake(kind: .water, amount: Double(1200 + day * 150), date: date, source: "Water"))
        }
        return store
    }
}
