import Foundation
import Testing
@testable import SeaweedData
import SeaweedModel

@MainActor
struct BudgetStoreTests {
    @Test func inMemoryStoreHasNoProblem() {
        let store = BudgetStore(inMemory: true)
        #expect(store.problem == nil)
        #expect(!store.isTemporary)
    }

    @Test func unopenableStoreFallsBackAndReportsIt() throws {
        // A regular file where the database's folder should be makes opening fail.
        let blocker = FileManager.default.temporaryDirectory.appending(path: "seaweed-blocker-\(UUID())")
        try Data("x".utf8).write(to: blocker)
        defer { try? FileManager.default.removeItem(at: blocker) }

        let store = BudgetStore(inMemory: false, storeURL: blocker.appending(path: "Seaweed.store"))

        #expect(store.problem == .couldNotOpen)
        #expect(store.isTemporary)

        // Still usable, so the person can keep going after the alert.
        store.save(Expense(amount: 12, category: .groceries, note: "Milk"))
        #expect(store.expenses.count == 1)
        // A later save doesn't hide the open failure before it's been shown.
        #expect(store.problem == .couldNotOpen)
    }

    @Test func dismissingClearsTheProblem() {
        let store = BudgetStore(inMemory: true)
        store.problem = .couldNotSave
        store.problem = nil
        #expect(store.problem == nil)
    }
}
