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
        // Write permission is visible to the app; if both were turned off, say so.
        if types.allSatisfy({ store.authorizationStatus(for: $0) == .sharingDenied }) {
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
    public private(set) var lastError: String?
    /// The last Apple Health problem, shown in Settings.
    public private(set) var healthError: String?

    /// Set to sync with Apple Health; `nil` keeps everything in the app.
    public var health: (any HealthSyncing)?

    private let context: ModelContext

    /// - Parameter inMemory: Use `true` for previews and tests.
    public init(inMemory: Bool = false) {
        let schema = Schema([IntakeRecord.self])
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
            lastError = error.localizedDescription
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
            lastError = error.localizedDescription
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
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
        reload()
    }

    private func reload() {
        do {
            intakes = try context.fetch(FetchDescriptor<IntakeRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])).map(\.intake)
        } catch {
            lastError = error.localizedDescription
        }
    }
}

extension FuelStore {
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
