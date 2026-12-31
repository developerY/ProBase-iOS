import Foundation
import Testing
@testable import GoSwiftData
import GoSwiftModel

/// Records what would have been sent to Apple Health.
actor FakeHealth: HealthSyncing {
    var saved: [UUID] = []
    var deleted: [UUID] = []

    func requestAccess() async throws {}
    func save(_ intake: Intake) async throws { saved.append(intake.id) }
    func delete(_ intakeIDs: [UUID]) async throws { deleted += intakeIDs }
}

@MainActor
struct FuelStoreTests {
    @Test func logsNewestFirstAndDeletes() {
        let store = FuelStore(inMemory: true)
        let older = Intake(kind: .water, amount: 250, date: .now.addingTimeInterval(-60), source: "Water")
        let newer = Intake(kind: .caffeine, amount: 95, date: .now, source: "Coffee")
        store.log(older)
        store.log(newer)
        store.log(Intake(kind: .water, amount: 0, source: "Nothing"))
        #expect(store.intakes.map(\.id) == [newer.id, older.id])

        store.delete(newer)
        #expect(store.intakes.map(\.id) == [older.id])
        store.deleteAll()
        #expect(store.intakes.isEmpty)
        #expect(store.problem == nil)
    }

    @Test func syncsWithHealthWhenOn() async throws {
        let store = FuelStore(inMemory: true)
        let health = FakeHealth()
        store.health = health
        let coffee = Intake(kind: .caffeine, amount: 95, source: "Coffee")
        store.log(coffee)
        store.delete(coffee)
        // Health work runs in the background; give it a moment.
        for _ in 0..<50 where await health.deleted.isEmpty {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(await health.saved == [coffee.id])
        #expect(await health.deleted == [coffee.id])
    }

    @Test func staysLocalWhenHealthIsOff() {
        let store = FuelStore(inMemory: true)
        store.log(Intake(kind: .water, amount: 500, source: "Water"))
        #expect(store.health == nil)
        #expect(store.intakes(on: .now).count == 1)
    }
}

@MainActor
@Suite("FuelStore storage")
struct FuelStoreStorageTests {
    @Test func unopenableStoreFallsBackAndReportsIt() throws {
        // A file where the store's folder should be makes opening fail.
        let blocker = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try Data("not a folder".utf8).write(to: blocker)
        defer { try? FileManager.default.removeItem(at: blocker) }

        let store = FuelStore(storeURL: blocker.appending(path: "GoSwift.store"))
        #expect(store.isTemporary)
        #expect(store.problem == .couldNotOpen)
        // The temporary store still works, and the more important problem isn't replaced.
        store.log(Intake(kind: .water, amount: 250, source: "Water"))
        #expect(store.intakes.count == 1)
        #expect(store.problem == .couldNotOpen)
    }

    @Test func logIsKeptAcrossLaunches() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "GoSwift.store")

        FuelStore(storeURL: url).log(Intake(kind: .caffeine, amount: 95, source: "Coffee"))
        let reopened = FuelStore(storeURL: url)
        #expect(reopened.intakes.count == 1)
        #expect(reopened.problem == nil)
        #expect(!reopened.isTemporary)
    }

    @Test func sampleDataHasAWeekAndNoProblem() {
        let store = FuelStore.sample()
        #expect(store.problem == nil)
        #expect(DayTotals.lastDays(7, intakes: store.intakes).count { $0.caffeineMg > 0 } >= 6)
    }
}
