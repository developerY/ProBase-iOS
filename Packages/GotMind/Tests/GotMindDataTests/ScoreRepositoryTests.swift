import Testing
@testable import GotMindData
import GotMindModel

@MainActor
@Suite("ScoreRepository")
struct ScoreRepositoryTests {
    @Test func bestScoreIsPerGame() {
        let repository = ScoreRepository(inMemory: true)
        repository.record(GameScore(game: .memBlox, points: 10))
        repository.record(GameScore(game: .memBlox, points: 30))
        repository.record(GameScore(game: .mindWave, points: 50))

        #expect(repository.best(for: .memBlox)?.points == 30)
        #expect(repository.best(for: .mindWave)?.points == 50)
    }

    @Test func emptyRepositoryHasNoBest() {
        #expect(ScoreRepository(inMemory: true).best(for: .memBlox) == nil)
    }
}
