import Foundation

/// Games offered by GotMind.
public enum Game: String, CaseIterable, Codable, Sendable, Identifiable, Hashable {
    case memBlox
    case mindWave

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .memBlox: String(localized: "MemBlox")
        case .mindWave: String(localized: "MindWave")
        }
    }

    public var subtitle: String {
        switch self {
        case .memBlox: String(localized: "Match falling tiles from memory")
        case .mindWave: String(localized: "Repeat sequences of tones and melodies")
        }
    }

    public var systemImage: String {
        switch self {
        case .memBlox: "square.grid.3x3.fill"
        case .mindWave: "waveform"
        }
    }
}

/// A finished game result.
public struct GameScore: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var game: Game
    public var points: Int
    public var date: Date
    /// Stage reached.
    public var stage: Int?
    /// MemBlox letter grade, S to D.
    public var rank: String?

    public init(id: UUID = UUID(), game: Game, points: Int, date: Date = .now, stage: Int? = nil, rank: String? = nil) {
        self.id = id
        self.game = game
        self.points = points
        self.date = date
        self.stage = stage
        self.rank = rank
    }
}

/// Zen / calm activities.
public enum CalmActivity: String, CaseIterable, Sendable, Identifiable, Hashable {
    case breathing
    case guidedMeditation
    case mindfulness
    case soundscapes
    case quietTime
    case teaCeremony

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .breathing: String(localized: "Breathing")
        case .guidedMeditation: String(localized: "Guided Meditation")
        case .mindfulness: String(localized: "Mindfulness")
        case .soundscapes: String(localized: "Soundscapes")
        case .quietTime: String(localized: "Quiet Time")
        case .teaCeremony: String(localized: "Tea Ceremony")
        }
    }

    public var systemImage: String {
        switch self {
        case .breathing: "wind"
        case .guidedMeditation: "figure.mind.and.body"
        case .mindfulness: "leaf"
        case .soundscapes: "speaker.wave.2"
        case .quietTime: "moon.stars"
        case .teaCeremony: "cup.and.saucer"
        }
    }
}
