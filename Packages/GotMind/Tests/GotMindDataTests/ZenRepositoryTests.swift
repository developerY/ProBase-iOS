import Foundation
import Testing
@testable import GotMindData
import GotMindModel

@MainActor
@Suite("ZenRepository")
struct ZenRepositoryTests {
    @Test func recordsNewestFirst() {
        let repository = ZenRepository(inMemory: true)
        repository.record(ZenSession(activity: .breathing, title: "Old", date: .now.addingTimeInterval(-100), duration: 60))
        repository.record(ZenSession(activity: .meditation, title: "New", date: .now, duration: 300))
        #expect(repository.sessions.map(\.title) == ["New", "Old"])
        #expect(repository.stats.totalMinutes == 6)
    }

    @Test func skipsSessionsThatAreTooShort() {
        let repository = ZenRepository(inMemory: true)
        repository.record(ZenSession(activity: .breathing, title: "Peek", duration: 5))
        #expect(repository.sessions.isEmpty)
    }

    @Test func deletes() throws {
        let repository = ZenRepository(inMemory: true)
        repository.record(ZenSession(activity: .quietTime, title: "A", duration: 60))
        repository.record(ZenSession(activity: .quietTime, title: "B", duration: 60))
        let first = try #require(repository.sessions.first)
        repository.delete(first)
        #expect(repository.sessions.count == 1)
        repository.deleteAll()
        #expect(repository.sessions.isEmpty)
    }

    @Test func sharesTheStoreWithScores() {
        let store = GotMindStore(inMemory: true)
        let scores = ScoreRepository(store: store)
        let zen = ZenRepository(store: store)
        scores.record(GameScore(game: .memBlox, points: 10))
        zen.record(ZenSession(activity: .breathing, title: "Relaxing", duration: 60))
        #expect(scores.scores.count == 1)
        #expect(zen.sessions.count == 1)
        #expect(store.openError == nil)
    }
}
