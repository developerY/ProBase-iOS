import Foundation
import Testing
@testable import GotMindData
import GotMindModel

@MainActor
@Suite("LearnRepository")
struct LearnRepositoryTests {
    @Test func finishingKeepsTheFirstDate() {
        let repository = LearnRepository(inMemory: true)
        let first = Date(timeIntervalSince1970: 1_000_000)
        repository.finish("galaxies", at: first)
        repository.finish("galaxies", at: .now)
        #expect(repository.isFinished("galaxies"))
        #expect(repository.progress["galaxies"]?.finishedAt == first)
        #expect(repository.stats.finished == 1)
    }

    @Test func onlyTheFirstAnswerCounts() {
        let repository = LearnRepository(inMemory: true)
        repository.answer("memory", correctly: false)
        repository.answer("memory", correctly: true)
        #expect(repository.progress["memory"]?.answeredCorrectly == false)
        #expect(repository.stats.correctAnswers == 0)
    }

    @Test func savesAndUnsaves() {
        let repository = LearnRepository(inMemory: true)
        repository.toggleSaved("neurons")
        repository.toggleSaved("memory")
        #expect(repository.isSaved("neurons"))
        #expect(Set(repository.savedLessonIDs) == ["neurons", "memory"])
        repository.toggleSaved("neurons")
        #expect(!repository.isSaved("neurons"))
        #expect(repository.savedLessonIDs == ["memory"])
    }

    @Test func deleteAllForgetsEverything() {
        let repository = LearnRepository(inMemory: true)
        repository.finish("galaxies")
        repository.toggleSaved("memory")
        repository.deleteAll()
        #expect(repository.progress.isEmpty)
        #expect(repository.problem == nil)
    }

    @Test func progressIsKeptAcrossLaunches() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "GotMind.store")

        LearnRepository(store: GotMindStore(url: url)).finish("galaxies")
        let reopened = LearnRepository(store: GotMindStore(url: url))
        #expect(reopened.isFinished("galaxies"))
        #expect(reopened.problem == nil)
    }
}

@MainActor
@Suite("GotMindStore")
struct GotMindStoreTests {
    @Test func unopenableStoreFallsBackAndEveryRepositoryReportsIt() throws {
        // A file where the store's folder should be makes opening fail.
        let blocker = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try Data("not a folder".utf8).write(to: blocker)
        defer { try? FileManager.default.removeItem(at: blocker) }

        let store = GotMindStore(url: blocker.appending(path: "GotMind.store"))
        #expect(store.isTemporary)
        let scores = ScoreRepository(store: store)
        let zen = ZenRepository(store: store)
        let learn = LearnRepository(store: store)
        #expect(scores.problem == .couldNotOpen)
        #expect(zen.problem == .couldNotOpen)
        #expect(learn.problem == .couldNotOpen)

        // The temporary store still works for this session.
        learn.finish("galaxies")
        scores.record(GameScore(game: .memBlox, points: 10))
        #expect(learn.isFinished("galaxies"))
        #expect(scores.scores.count == 1)
        #expect(learn.problem == .couldNotOpen)
    }

    @Test func clearAllDeletesEveryGamesScores() {
        let scores = ScoreRepository(inMemory: true)
        scores.record(GameScore(game: .memBlox, points: 10))
        scores.record(GameScore(game: .mindWave, points: 20))
        scores.clearAll()
        #expect(scores.scores.isEmpty)
        #expect(scores.problem == nil)
    }
}
