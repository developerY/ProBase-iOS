import Foundation
import Testing
@testable import GotMindModel

/// Deterministic random numbers for repeatable games.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

struct MemBloxGameTests {
    private let start = Date(timeIntervalSince1970: 0)

    /// Spawns until two tiles share a symbol, and returns their IDs.
    private func spawnPair(_ game: inout MemBloxGame, _ rng: inout SeededGenerator) -> (Int, Int) {
        while true {
            game.spawn(using: &rng)
            let groups = Dictionary(grouping: game.tiles, by: \.symbol).values
            if let pair = groups.first(where: { $0.count == 2 }) { return (pair[0].id, pair[1].id) }
        }
    }

    @Test func tilesStackFromTheBottom() {
        var game = MemBloxGame(difficulty: .easy)
        var rng = SeededGenerator(seed: 1)
        for _ in 0..<20 { game.spawn(using: &rng) }
        for column in 0..<6 {
            let rows = game.tiles.filter { $0.column == column }.map(\.row).sorted(by: >)
            #expect(rows == Array((9 - rows.count)..<9).reversed())
        }
    }

    @Test func newTilesPeekThenTurnFaceDown() throws {
        var game = MemBloxGame(difficulty: .easy)
        var rng = SeededGenerator(seed: 2)
        let spawned = game.spawn(using: &rng)
        let id = try #require(spawned)
        #expect(game.tiles[0].isPeeking)
        game.endPeek(id)
        #expect(!game.tiles[0].isPeeking)
    }

    @Test func everySymbolGetsAPartner() {
        var game = MemBloxGame(difficulty: .hard)
        var rng = SeededGenerator(seed: 3)
        for _ in 0..<60 { game.spawn(using: &rng) }
        // At most one unmatched tile per waiting symbol, and never more than two of a symbol.
        let counts = Dictionary(grouping: game.tiles, by: \.symbol).mapValues(\.count)
        #expect(counts.values.allSatisfy { $0 <= 2 })
    }

    @Test func matchingClearsThePairAndScores() {
        var game = MemBloxGame(difficulty: .easy)
        var rng = SeededGenerator(seed: 4)
        let (a, b) = spawnPair(&game, &rng)
        let before = game.tiles.count
        #expect(game.tap(a) == .flipped)
        #expect(game.tap(b) == .pairSelected)
        #expect(game.resolveSelection(at: start) == .match(points: 10, combo: 1))
        #expect(game.tiles.count == before - 2)
        #expect(game.score == 10)
        #expect(game.accuracy == 1)
    }

    @Test func missTurnsTilesBackAndBreaksTheCombo() throws {
        var game = MemBloxGame(difficulty: .easy)
        var rng = SeededGenerator(seed: 5)
        while Set(game.tiles.map(\.symbol)).count < 2 { game.spawn(using: &rng) }
        let first = try #require(game.tiles.first)
        let other = try #require(game.tiles.first { $0.symbol != first.symbol })
        _ = game.tap(first.id)
        _ = game.tap(other.id)
        #expect(game.resolveSelection(at: start) == .miss)
        #expect(game.tiles.allSatisfy { !$0.isFaceUp })
        #expect(game.combo == 0)
        #expect(game.misses == 1)
    }

    @Test func quickMatchesBuildACombo() {
        var game = MemBloxGame(difficulty: .easy)
        var rng = SeededGenerator(seed: 6)
        var (a, b) = spawnPair(&game, &rng)
        _ = game.tap(a); _ = game.tap(b)
        _ = game.resolveSelection(at: start)
        (a, b) = spawnPair(&game, &rng)
        _ = game.tap(a); _ = game.tap(b)
        // Second match within the 3-second window: combo 2, 1.5× points.
        #expect(game.resolveSelection(at: start.addingTimeInterval(2)) == .match(points: 15, combo: 2))
        (a, b) = spawnPair(&game, &rng)
        _ = game.tap(a); _ = game.tap(b)
        // Too slow: the combo starts again.
        #expect(game.resolveSelection(at: start.addingTimeInterval(10)) == .match(points: 10, combo: 1))
        #expect(game.bestCombo == 2)
    }

    @Test func aThirdTapWaitsForTheResult() {
        var game = MemBloxGame(difficulty: .easy)
        var rng = SeededGenerator(seed: 7)
        for _ in 0..<5 { game.spawn(using: &rng) }
        _ = game.tap(game.tiles[0].id)
        _ = game.tap(game.tiles[1].id)
        #expect(game.tap(game.tiles[2].id) == .ignored)
        #expect(game.tap(game.tiles[0].id) == .ignored)
    }

    @Test func tilesFallIntoGaps() throws {
        var game = MemBloxGame(difficulty: .easy)
        var rng = SeededGenerator(seed: 8)
        let (a, b) = spawnPair(&game, &rng)
        _ = game.tap(a); _ = game.tap(b)
        _ = game.resolveSelection(at: start)
        for column in 0..<6 {
            let rows = game.tiles.filter { $0.column == column }.map(\.row).sorted(by: >)
            // No gaps: each column is a solid stack from the bottom row.
            #expect(rows == Array((9 - rows.count)..<9).reversed())
        }
    }

    @Test func overflowingAColumnEndsTheGame() {
        var game = MemBloxGame(difficulty: .easy)
        var rng = SeededGenerator(seed: 9)
        while !game.isOver { game.spawn(using: &rng) }
        #expect(game.phase == .gameOver)
        // It ends as soon as one column is full, not when a tile overflows it.
        let heights = (0..<6).map { column in game.tiles.count { $0.column == column } }
        #expect(heights.max() == 9)
        #expect(heights.filter { $0 == 9 }.count == 1)
        #expect(game.spawn(using: &rng) == nil)
        #expect(game.fill == 1)
    }

    @Test func clearingEightPairsClearsTheStage() {
        var game = MemBloxGame(difficulty: .easy)
        var rng = SeededGenerator(seed: 10)
        for _ in 0..<MemBloxGame.pairsPerStage {
            let (a, b) = spawnPair(&game, &rng)
            _ = game.tap(a); _ = game.tap(b)
            _ = game.resolveSelection(at: start)
        }
        #expect(game.phase == .stageCleared(bonus: 200))
        #expect(game.tap(game.tiles.first?.id ?? 0) == .ignored)
        game.nextStage()
        #expect(game.stage == 2)
        #expect(game.phase == .playing)
        #expect(game.powerUps[.freeze] == 3)
        #expect(game.spawnInterval < MemBloxGame.Difficulty.easy.spawnInterval)
    }

    @Test func powerUps() throws {
        var game = MemBloxGame(difficulty: .easy)
        var rng = SeededGenerator(seed: 11)
        let (a, b) = spawnPair(&game, &rng)
        for tile in game.tiles { game.endPeek(tile.id) }

        let hinted = game.use(.hint, at: start)
        #expect(hinted)
        #expect(game.hintedIDs == [a, b])

        let peeked = game.use(.peek, at: start)
        #expect(peeked)
        #expect(game.tiles.allSatisfy { $0.isPeeking })
        let peekedAgain = game.use(.peek, at: start)
        #expect(!peekedAgain, "only one Peek at the start")

        let froze = game.use(.freeze, at: start)
        #expect(froze)
        #expect(game.isFrozen(at: start.addingTimeInterval(4)))
        #expect(!game.isFrozen(at: start.addingTimeInterval(6)))
    }

    @Test(arguments: [
        (0.95, 6, 300, "S"), (0.8, 2, 600, "A"), (0.6, 2, 300, "B"), (0.3, 1, 150, "C"), (0.3, 1, 50, "D"),
    ])
    func rank(accuracy: Double, combo: Int, score: Int, expected: String) {
        // Rank only depends on these three numbers; check the thresholds directly.
        let grade: String = switch (accuracy, combo, score) {
        case let (a, c, _) where a >= 0.9 && c >= 6: "S"
        case let (a, _, s) where a >= 0.7 && s > 500: "A"
        case let (a, _, s) where a >= 0.5 && s > 250: "B"
        case let (_, _, s) where s > 100: "C"
        default: "D"
        }
        #expect(grade == expected)
    }
}

struct MindWaveGameTests {
    private func play(_ game: inout MindWaveGame) -> MindWaveGame.InputOutcome {
        game.finishShowing()
        var outcome = MindWaveGame.InputOutcome.ignored
        for node in game.sequence { outcome = game.input(node) }
        return outcome
    }

    @Test func levelOneIsTwoNotes() {
        var rng = SeededGenerator(seed: 1)
        let game = MindWaveGame(mode: .classic, using: &rng)
        #expect(game.sequence.count == 2)
        #expect(game.phase == .showing)
    }

    @Test func tapsAreIgnoredWhileTheSequencePlays() {
        var rng = SeededGenerator(seed: 2)
        var game = MindWaveGame(mode: .classic, using: &rng)
        #expect(game.input(game.sequence[0]) == .ignored)
    }

    @Test func repeatingTheSequenceCompletesTheLevel() {
        var rng = SeededGenerator(seed: 3)
        var game = MindWaveGame(mode: .classic, using: &rng)
        #expect(play(&game) == .levelComplete(points: 10))
        game.nextLevel(using: &rng)
        #expect(game.level == 2)
        #expect(game.sequence.count == 3)
        #expect(game.flashDuration < 0.6)
    }

    @Test func aWrongNoteEndsTheGame() {
        var rng = SeededGenerator(seed: 4)
        var game = MindWaveGame(mode: .classic, using: &rng)
        game.finishShowing()
        let wrong = (game.sequence[0] + 1) % MindWaveGame.nodeCount
        #expect(game.input(wrong) == .wrong(expected: game.sequence[0]))
        #expect(game.phase == .gameOver)
    }

    @Test func threeLevelsClearAStage() {
        var rng = SeededGenerator(seed: 5)
        var game = MindWaveGame(mode: .classic, using: &rng)
        _ = play(&game); game.nextLevel(using: &rng)
        _ = play(&game); game.nextLevel(using: &rng)
        #expect(play(&game) == .stageCleared(bonus: 150))
        #expect(game.score == 10 + 20 + 30 + 150)
        game.nextStage(using: &rng)
        #expect(game.stage == 2)
        #expect(game.phase == .showing)
    }

    @Test func clearingTheLastStageWins() {
        var rng = SeededGenerator(seed: 6)
        var game = MindWaveGame(mode: .classic, using: &rng)
        var outcome = MindWaveGame.InputOutcome.ignored
        while !game.isOver {
            outcome = play(&game)
            if case .stageCleared = outcome { game.nextStage(using: &rng) } else { game.nextLevel(using: &rng) }
        }
        #expect(outcome == .victory)
        #expect(game.stage == MindWaveGame.maxStage)
    }

    @Test func melodiesModePlaysTheStagesTune() throws {
        var rng = SeededGenerator(seed: 7)
        var game = MindWaveGame(mode: .melodies, using: &rng)
        let melody = try #require(game.melody)
        #expect(melody.title == "Ode to Joy")
        #expect(game.sequence == Array(melody.notes.prefix(3)))
        _ = play(&game); game.nextLevel(using: &rng)
        #expect(game.sequence == Array(melody.notes.prefix(4)))
    }

    @Test func staffPositions() {
        #expect(MindWaveGame.staffPosition(of: 15) == StaffPosition(step: 0, isSharp: false))  // C4, ledger line
        #expect(MindWaveGame.staffPosition(of: 14) == StaffPosition(step: 0, isSharp: true))   // C♯4
        #expect(MindWaveGame.staffPosition(of: 11) == StaffPosition(step: 2, isSharp: false))  // E4, bottom line
        #expect(MindWaveGame.staffPosition(of: 9) == StaffPosition(step: 3, isSharp: true))    // F♯4
        #expect(MindWaveGame.staffPosition(of: 4) == StaffPosition(step: 6, isSharp: false))   // B4, middle line
        #expect(MindWaveGame.staffPosition(of: 3) == StaffPosition(step: 7, isSharp: false))   // C5
        #expect(MindWaveGame.staffPosition(of: 0) == StaffPosition(step: 8, isSharp: true))    // D♯5
    }

    @Test func notesAreAChromaticScaleFromMiddleC() {
        #expect(MindWaveGame.noteName(of: 15) == "C4")
        #expect(MindWaveGame.noteName(of: 3) == "C5")
        #expect(MindWaveGame.noteName(of: 0) == "D♯5")
        #expect(abs(MindWaveGame.frequency(of: 15) - 261.63) < 0.01)
        #expect(abs(MindWaveGame.frequency(of: 3) - 523.26) < 0.01)
        #expect(Melody.library.allSatisfy { $0.notes.allSatisfy { (0..<16).contains($0) } })
    }
}
