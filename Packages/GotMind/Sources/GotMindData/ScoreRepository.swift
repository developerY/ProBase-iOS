import Foundation
import Observation
import SwiftData
import GotMindModel

/// SwiftData entity for a game score.
@Model
final class ScoreRecord {
    @Attribute(.unique) var id: UUID
    var gameRawValue: String
    var points: Int
    var date: Date
    // Optional, so stores from before stages and ranks migrate automatically.
    var stage: Int?
    var rank: String?

    init(_ score: GameScore) {
        id = score.id
        gameRawValue = score.game.rawValue
        points = score.points
        date = score.date
        stage = score.stage
        rank = score.rank
    }

    var score: GameScore? {
        Game(rawValue: gameRawValue).map {
            GameScore(id: id, game: $0, points: points, date: date, stage: stage, rank: rank)
        }
    }
}

/// Score storage used by feature modules.
@MainActor
@Observable
public final class ScoreRepository {
    public private(set) var scores: [GameScore] = []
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

    public static func preview() -> ScoreRepository {
        let repository = ScoreRepository(inMemory: true)
        repository.record(GameScore(game: .memBlox, points: 1_250, stage: 6, rank: "A"))
        repository.record(GameScore(game: .memBlox, points: 980, stage: 5, rank: "B"))
        repository.record(GameScore(game: .memBlox, points: 310, stage: 2, rank: "C"))
        repository.record(GameScore(game: .mindWave, points: 640, stage: 4))
        repository.record(GameScore(game: .mindWave, points: 220, stage: 2))
        return repository
    }

    public func record(_ score: GameScore) {
        context.insert(ScoreRecord(score))
        do {
            try context.save()
        } catch {
            report(.couldNotSave)
        }
        reload()
    }

    /// The highest scores for a game, best first.
    public func top(for game: Game, limit: Int = 10) -> [GameScore] {
        Array(scores.filter { $0.game == game }.prefix(limit))
    }

    /// Deletes every score for a game.
    public func clear(_ game: Game) {
        let raw = game.rawValue
        do {
            try context.delete(model: ScoreRecord.self, where: #Predicate { $0.gameRawValue == raw })
            try context.save()
        } catch {
            report(.couldNotSave)
        }
        reload()
    }

    /// Deletes every score for every game.
    public func clearAll() {
        do {
            try context.delete(model: ScoreRecord.self)
            try context.save()
        } catch {
            report(.couldNotSave)
        }
        reload()
    }

    /// Highest score for a game, or `nil` if it hasn't been played.
    public func best(for game: Game) -> GameScore? {
        scores.filter { $0.game == game }.max { $0.points < $1.points }
    }

    /// Records a problem without hiding an unshown `couldNotOpen`, which matters more.
    private func report(_ new: StorageProblem) {
        if problem != .couldNotOpen { problem = new }
    }

    private func reload() {
        let descriptor = FetchDescriptor<ScoreRecord>(sortBy: [SortDescriptor(\.points, order: .reverse)])
        do {
            scores = try context.fetch(descriptor).compactMap(\.score)
        } catch {
            report(.couldNotOpen)
        }
    }
}
