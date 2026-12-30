import Foundation

/// MemBlox: tiles drop into columns showing their symbol for a moment, then turn face down.
/// Tap two matching tiles to clear them before any column overflows.
///
/// A plain value type driven by its caller (a timer spawns tiles, taps flip them), so every rule
/// can be tested with a seeded random generator.
public struct MemBloxGame: Sendable {
    public enum Difficulty: String, CaseIterable, Codable, Sendable, Identifiable {
        case easy, medium, hard

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .easy: String(localized: "Easy")
            case .medium: String(localized: "Medium")
            case .hard: String(localized: "Hard")
            }
        }

        /// Sized for a phone screen; larger boards make tiles too small to tap.
        public var columns: Int {
            switch self { case .easy: 6; case .medium: 7; case .hard: 8 }
        }

        public var rows: Int {
            switch self { case .easy: 9; case .medium: 11; case .hard: 13 }
        }

        /// Seconds between tiles at the start of the game.
        public var spawnInterval: Double {
            switch self { case .easy: 4.0; case .medium: 3.2; case .hard: 2.4 }
        }
    }

    public enum PowerUp: String, CaseIterable, Codable, Sendable, Identifiable {
        /// Stops new tiles for a few seconds.
        case freeze
        /// Shows every tile's symbol briefly.
        case peek
        /// Highlights one matching pair.
        case hint

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .freeze: String(localized: "Freeze")
            case .peek: String(localized: "Peek")
            case .hint: String(localized: "Hint")
            }
        }

        public var systemImage: String {
            switch self {
            case .freeze: "snowflake"
            case .peek: "eye"
            case .hint: "lightbulb"
            }
        }
    }

    public enum Phase: Sendable, Equatable {
        case playing
        case stageCleared(bonus: Int)
        case gameOver
        case victory
    }

    public struct Tile: Identifiable, Hashable, Sendable {
        public let id: Int
        public let symbol: String
        public internal(set) var column: Int
        public internal(set) var row: Int
        /// Selected by the player.
        public internal(set) var isFaceUp = false
        /// Showing its symbol because it just landed or Peek is on.
        public internal(set) var isPeeking = true
    }

    public enum TapOutcome: Equatable, Sendable {
        case ignored
        case flipped
        /// Two tiles are face up; call `resolveSelection(at:)` after a short pause.
        case pairSelected
    }

    public enum MatchOutcome: Equatable, Sendable {
        case match(points: Int, combo: Int)
        case miss
    }

    public static let maxStage = 10
    public static let pairsPerStage = 8
    public static let peekDuration: Double = 2.5
    public static let freezeDuration: Double = 5
    /// Matches within this many seconds of the last one build a combo.
    public static let comboWindow: Double = 3

    /// Distinct, easy-to-tell-apart symbols.
    static let symbols = [
        "🍎", "🍋", "🍇", "🍉", "🍓", "🥝", "🥥", "🌽", "🥕", "🍄",
        "🐶", "🐱", "🦊", "🐼", "🐸", "🐙", "🦋", "🐢", "🦉", "🐝",
        "⚽️", "🏀", "🎲", "🎸", "🚀", "⛵️", "🚲", "🎈", "🔑", "💎",
        "🌙", "⭐️", "🔥", "❄️", "🌈", "🌵",
    ]

    public let difficulty: Difficulty
    public private(set) var tiles: [Tile] = []
    public private(set) var phase: Phase = .playing
    public private(set) var score = 0
    public private(set) var stage = 1
    public private(set) var pairsInStage = 0
    public private(set) var pairsMatched = 0
    public private(set) var combo = 0
    public private(set) var bestCombo = 0
    public private(set) var misses = 0
    public private(set) var powerUps: [PowerUp: Int] = [.freeze: 2, .peek: 1, .hint: 2]
    public private(set) var hintedIDs: Set<Int> = []
    public private(set) var frozenUntil: Date?

    private var nextID = 0
    private var spawnCount = 0
    private var lastMatchAt: Date?
    /// Symbols on the board that are still waiting for their partner tile.
    private var waitingForPartner: [String] = []

    public init(difficulty: Difficulty) {
        self.difficulty = difficulty
    }

    // MARK: - Derived

    public var isOver: Bool { phase == .gameOver || phase == .victory }

    /// Share of taps on pairs that matched.
    public var accuracy: Double {
        let attempts = pairsMatched + misses
        return attempts == 0 ? 0 : Double(pairsMatched) / Double(attempts)
    }

    /// Letter grade for the run, from accuracy, combos and score.
    public var rank: String {
        switch (accuracy, bestCombo, score) {
        case let (a, c, _) where a >= 0.9 && c >= 6: "S"
        case let (a, _, s) where a >= 0.7 && s > 500: "A"
        case let (a, _, s) where a >= 0.5 && s > 250: "B"
        case let (_, _, s) where s > 100: "C"
        default: "D"
        }
    }

    /// Tiles in the tallest column as a share of the board height; above 0.75 the board is in danger.
    public var fill: Double {
        let tallest = (0..<difficulty.columns).map { column in tiles.count { $0.column == column } }.max() ?? 0
        return Double(tallest) / Double(difficulty.rows)
    }

    /// Seconds until the next tile. Speeds up by up to 40% over the stages.
    public var spawnInterval: Double {
        let progress = Double(stage - 1) / Double(Self.maxStage - 1)
        return difficulty.spawnInterval * (1 - progress * 0.4)
    }

    public func isFrozen(at now: Date) -> Bool {
        frozenUntil.map { now < $0 } ?? false
    }

    // MARK: - Spawning

    /// Drops a tile into a random column. The game is over once any column reaches the top.
    /// - Returns: The new tile's ID, so the caller can end its peek after `peekDuration`.
    @discardableResult
    public mutating func spawn(using rng: inout some RandomNumberGenerator) -> Int? {
        guard phase == .playing else { return nil }
        let column = Int.random(in: 0..<difficulty.columns, using: &rng)
        let height = tiles.count { $0.column == column }
        guard height < difficulty.rows else {
            phase = .gameOver
            return nil
        }

        let symbol: String
        let startPair = waitingForPartner.isEmpty
            || (waitingForPartner.count < difficulty.columns && (spawnCount < 6 || Bool.random(using: &rng)))
        if startPair {
            // Skip symbols already on the board, so a tap only ever has one possible partner.
            let onBoard = Set(tiles.map(\.symbol))
            let available = Self.symbols.filter { !onBoard.contains($0) }
            symbol = available.randomElement(using: &rng) ?? Self.symbols[0]
            waitingForPartner.append(symbol)
        } else {
            symbol = waitingForPartner.remove(at: Int.random(in: 0..<waitingForPartner.count, using: &rng))
        }

        let tile = Tile(id: nextID, symbol: symbol, column: column, row: difficulty.rows - 1 - height)
        nextID += 1
        spawnCount += 1
        tiles.append(tile)
        // A column that reaches the top ends the game straight away.
        if height + 1 >= difficulty.rows { phase = .gameOver }
        return tile.id
    }

    /// Turns a tile face down once its landing peek is over.
    public mutating func endPeek(_ id: Int) {
        guard let index = tiles.firstIndex(where: { $0.id == id }) else { return }
        tiles[index].isPeeking = false
    }

    // MARK: - Playing

    public mutating func tap(_ id: Int) -> TapOutcome {
        guard phase == .playing,
              let index = tiles.firstIndex(where: { $0.id == id }),
              !tiles[index].isFaceUp else { return .ignored }
        let selected = tiles.count(where: \.isFaceUp)
        guard selected < 2 else { return .ignored }
        tiles[index].isFaceUp = true
        hintedIDs.remove(id)
        return selected == 1 ? .pairSelected : .flipped
    }

    /// Checks the two face-up tiles: clears them if they match, turns them back if not.
    public mutating func resolveSelection(at now: Date) -> MatchOutcome? {
        let selected = tiles.filter(\.isFaceUp)
        guard selected.count == 2 else { return nil }

        guard selected[0].symbol == selected[1].symbol else {
            for index in tiles.indices { tiles[index].isFaceUp = false }
            combo = 0
            misses += 1
            return .miss
        }

        let ids = Set(selected.map(\.id))
        tiles.removeAll { ids.contains($0.id) }
        hintedIDs.subtract(ids)
        applyGravity()

        combo = lastMatchAt.map { now.timeIntervalSince($0) < Self.comboWindow } == true ? combo + 1 : 1
        bestCombo = max(bestCombo, combo)
        lastMatchAt = now
        let points = Int(10 * (1 + Double(combo - 1) * 0.5))
        score += points
        pairsMatched += 1
        pairsInStage += 1

        if pairsInStage >= Self.pairsPerStage {
            let bonus = stage * 200
            score += bonus
            phase = stage >= Self.maxStage ? .victory : .stageCleared(bonus: bonus)
        }
        return .match(points: points, combo: combo)
    }

    /// Starts the next stage: the board stays, and each power-up gets one more use (up to 3).
    public mutating func nextStage() {
        guard case .stageCleared = phase else { return }
        stage += 1
        pairsInStage = 0
        for powerUp in PowerUp.allCases { powerUps[powerUp] = min((powerUps[powerUp] ?? 0) + 1, 3) }
        phase = .playing
    }

    // MARK: - Power-ups

    /// - Returns: `false` if none are left or it would have no effect.
    public mutating func use(_ powerUp: PowerUp, at now: Date) -> Bool {
        guard phase == .playing, (powerUps[powerUp] ?? 0) > 0 else { return false }
        switch powerUp {
        case .freeze:
            frozenUntil = now.addingTimeInterval(Self.freezeDuration)
        case .peek:
            guard !tiles.isEmpty else { return false }
            for index in tiles.indices { tiles[index].isPeeking = true }
        case .hint:
            let pair = Dictionary(grouping: tiles.filter { !$0.isFaceUp }, by: \.symbol).values.first { $0.count >= 2 }
            guard let pair else { return false }
            hintedIDs = Set(pair.prefix(2).map(\.id))
        }
        powerUps[powerUp, default: 0] -= 1
        return true
    }

    /// Ends Peek: every tile that isn't selected turns face down.
    public mutating func endPeekAll() {
        for index in tiles.indices { tiles[index].isPeeking = false }
    }

    // MARK: - Board

    /// Tiles fall to fill gaps left by cleared pairs. Row 0 is the top.
    private mutating func applyGravity() {
        for column in 0..<difficulty.columns {
            let stack = tiles.indices
                .filter { tiles[$0].column == column }
                .sorted { tiles[$0].row > tiles[$1].row }
            for (height, index) in stack.enumerated() {
                tiles[index].row = difficulty.rows - 1 - height
            }
        }
    }
}
