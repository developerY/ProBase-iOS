import Foundation

/// MindWave: a 4×4 grid of tones plays a sequence; repeat it. Each stage is three sequences,
/// and every level adds a note.
public struct MindWaveGame: Sendable {
    public enum Mode: String, CaseIterable, Codable, Sendable, Identifiable {
        /// Random sequences.
        case classic
        /// Real tunes, so the pattern is easier to hear than to see.
        case melodies

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .classic: String(localized: "Classic")
            case .melodies: String(localized: "Melodies")
            }
        }
    }

    public enum Phase: Sendable, Equatable {
        /// The game is playing the sequence; taps are ignored.
        case showing
        /// Waiting for the player to repeat it.
        case listening
        case stageCleared(bonus: Int)
        case gameOver
        case victory
    }

    public enum InputOutcome: Sendable, Equatable {
        case ignored
        case correct
        case levelComplete(points: Int)
        case stageCleared(bonus: Int)
        case victory
        case wrong(expected: Int)
    }

    public static let nodeCount = 16
    public static let maxStage = 10
    public static let levelsPerStage = 3

    public let mode: Mode
    public private(set) var sequence: [Int] = []
    public private(set) var phase: Phase = .showing
    public private(set) var level = 1
    public private(set) var stage = 1
    public private(set) var levelsInStage = 0
    public private(set) var score = 0
    private var inputCount = 0

    /// Starts at level 1 with a two-note sequence.
    public init(mode: Mode, using rng: inout some RandomNumberGenerator) {
        self.mode = mode
        sequence = makeSequence(using: &rng)
    }

    /// The melody for the current stage, in melodies mode.
    public var melody: Melody? {
        mode == .melodies ? Melody.library[(stage - 1) % Melody.library.count] : nil
    }

    public var isOver: Bool { phase == .gameOver || phase == .victory }

    /// How many notes of the sequence the player has repeated.
    public var progress: Int { inputCount }

    /// Seconds each note lights up; gets quicker with each level.
    public var flashDuration: Double { max(0.25, 0.6 - Double(level) * 0.03) }

    /// Call when the sequence has finished playing.
    public mutating func finishShowing() {
        if phase == .showing { phase = .listening }
    }

    public mutating func input(_ node: Int) -> InputOutcome {
        guard phase == .listening, inputCount < sequence.count else { return .ignored }
        let expected = sequence[inputCount]
        guard node == expected else {
            phase = .gameOver
            return .wrong(expected: expected)
        }
        inputCount += 1
        guard inputCount == sequence.count else { return .correct }

        let points = level * 10
        score += points
        levelsInStage += 1
        if levelsInStage >= Self.levelsPerStage {
            let bonus = stage * 150
            score += bonus
            if stage >= Self.maxStage {
                phase = .victory
                return .victory
            }
            phase = .stageCleared(bonus: bonus)
            return .stageCleared(bonus: bonus)
        }
        return .levelComplete(points: points)
    }

    /// After a completed level: the next, longer sequence.
    public mutating func nextLevel(using rng: inout some RandomNumberGenerator) {
        guard phase == .listening, inputCount == sequence.count else { return }
        level += 1
        startSequence(using: &rng)
    }

    /// After a cleared stage.
    public mutating func nextStage(using rng: inout some RandomNumberGenerator) {
        guard case .stageCleared = phase else { return }
        stage += 1
        levelsInStage = 0
        level += 1
        startSequence(using: &rng)
    }

    private mutating func startSequence(using rng: inout some RandomNumberGenerator) {
        sequence = makeSequence(using: &rng)
        inputCount = 0
        phase = .showing
    }

    /// Classic: `level + 1` random notes. Melodies: the stage's tune, a note longer each level.
    private func makeSequence(using rng: inout some RandomNumberGenerator) -> [Int] {
        if let melody {
            let length = min(levelsInStage + 3, melody.notes.count)
            return Array(melody.notes.prefix(length))
        }
        return (0...level).map { _ in Int.random(in: 0..<Self.nodeCount, using: &rng) }
    }

    // MARK: - Notes

    /// Nodes are a chromatic scale: node 15 (bottom right) is middle C, node 0 (top left) is D♯5.
    public static func frequency(of node: Int) -> Double {
        261.63 * pow(2, Double(15 - node) / 12)
    }

    public static func noteName(of node: Int) -> String {
        let names = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]
        let semitone = 15 - node
        return "\(names[semitone % 12])\(4 + semitone / 12)"
    }

    /// Where a node's note sits on a treble staff.
    public static func staffPosition(of node: Int) -> StaffPosition {
        // Letter steps above C for each semitone: C C♯ D D♯ E F F♯ G G♯ A A♯ B.
        let steps = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6]
        let sharps: Set = [1, 3, 6, 8, 10]
        let semitone = 15 - node
        return StaffPosition(step: steps[semitone % 12] + 7 * (semitone / 12), isSharp: sharps.contains(semitone % 12))
    }
}

/// A note's place on a treble staff.
public struct StaffPosition: Sendable, Equatable {
    /// Letter steps above middle C: C4 is 0 (on a ledger line below the staff), E4 is 2 (the bottom line).
    public let step: Int
    public let isSharp: Bool

    public init(step: Int, isSharp: Bool) {
        self.step = step
        self.isSharp = isSharp
    }
}

/// A short tune on the MindWave grid.
public struct Melody: Sendable, Equatable {
    public let title: String
    /// Node indices; see `MindWaveGame.frequency(of:)`.
    public let notes: [Int]

    static func node(_ semitoneAboveMiddleC: Int) -> Int { 15 - semitoneAboveMiddleC }

    /// Public-domain tunes and simple patterns, within the grid's C4–D♯5 range.
    public static let library: [Melody] = [
        // E E F G G F E D C C D E E D D
        Melody(title: "Ode to Joy", notes: [4, 4, 5, 7, 7, 5, 4, 2, 0, 0, 2, 4, 4, 2, 2].map(node)),
        // C C G G A A G F F E E D D C
        Melody(title: "Twinkle, Twinkle", notes: [0, 0, 7, 7, 9, 9, 7, 5, 5, 4, 4, 2, 2, 0].map(node)),
        Melody(title: "Major Arpeggio", notes: [0, 4, 7, 12, 7, 4, 0, 4, 7, 12].map(node)),
        // E D C D E E E D D D E G G
        Melody(title: "Mary's Lamb", notes: [4, 2, 0, 2, 4, 4, 4, 2, 2, 2, 4, 7, 7].map(node)),
        Melody(title: "Rising Wave", notes: [0, 2, 4, 5, 7, 9, 11, 12, 14, 15].map(node)),
        // C D E C C D E C E F G E F G
        Melody(title: "Frère Jacques", notes: [0, 2, 4, 0, 0, 2, 4, 0, 4, 5, 7, 4, 5, 7].map(node)),
    ]
}
