import Foundation

/// The water sports SeaCatz can check conditions for.
public enum Sport: String, CaseIterable, Codable, Sendable, Identifiable {
    case wingFoiling, kitesurfing, windsurfing, surfing, paddleboarding, sailing, parawing

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .wingFoiling: "Wing Foiling"
        case .kitesurfing: "Kitesurfing"
        case .windsurfing: "Windsurfing"
        case .surfing: "Surfing"
        case .paddleboarding: "Paddleboarding"
        case .sailing: "Sailing"
        case .parawing: "Parawing"
        }
    }

    /// Lowercase name for the middle of a sentence.
    public var phrase: String {
        switch self {
        case .paddleboarding: "paddleboarding"
        default: name.lowercased()
        }
    }

    public var symbol: String {
        switch self {
        case .wingFoiling: "figure.surfing"
        case .kitesurfing: "wind"
        case .windsurfing: "sailboat"
        case .surfing: "water.waves"
        case .paddleboarding: "figure.stand"
        case .sailing: "sailboat.fill"
        case .parawing: "paperplane"
        }
    }
}

/// The wind, wave and current ranges that suit one sport. Speeds are in m/s, heights in meters.
///
/// Each set of rules has an ID and version so a match can always say which rules produced it.
public struct SportRules: Hashable, Sendable {
    public var id: String
    public var version: String
    public var sport: Sport
    public var preferredWind: ClosedRange<Double>
    public var acceptableWind: ClosedRange<Double>
    /// How far gusts may run above the average wind before it counts as gusty.
    public var maxGustSpread: Double
    public var minPreferredWave: Double
    public var maxPreferredWave: Double
    public var maxAcceptableWave: Double
    /// Seconds. Zero means any period is fine.
    public var minPreferredPeriod: Double
    public var maxPreferredCurrent: Double
    /// Light-wind sports, where too much wind and strong drift rule a session out.
    public var prefersLightWind: Bool
    /// Sports that can't be judged without wave data.
    public var needsWaves: Bool

    public init(
        id: String, version: String, sport: Sport,
        preferredWind: ClosedRange<Double>, acceptableWind: ClosedRange<Double>, maxGustSpread: Double,
        minPreferredWave: Double = 0, maxPreferredWave: Double, maxAcceptableWave: Double,
        minPreferredPeriod: Double = 0, maxPreferredCurrent: Double,
        prefersLightWind: Bool = false, needsWaves: Bool = false
    ) {
        self.id = id
        self.version = version
        self.sport = sport
        self.preferredWind = preferredWind
        self.acceptableWind = acceptableWind
        self.maxGustSpread = maxGustSpread
        self.minPreferredWave = minPreferredWave
        self.maxPreferredWave = maxPreferredWave
        self.maxAcceptableWave = maxAcceptableWave
        self.minPreferredPeriod = minPreferredPeriod
        self.maxPreferredCurrent = maxPreferredCurrent
        self.prefersLightWind = prefersLightWind
        self.needsWaves = needsWaves
    }
}

/// The reviewed rules for each sport. A sport without rules gets no match, only raw conditions.
public struct RuleBook: Sendable {
    public var rules: [Sport: SportRules]

    public init(rules: [SportRules]) {
        self.rules = Dictionary(uniqueKeysWithValues: rules.map { ($0.sport, $0) })
    }

    public func rules(for sport: Sport) -> SportRules? {
        rules[sport]
    }

    /// The first rule set, tuned for intermediate riders at a windy, tidal coast.
    /// Parawing has no reviewed rules yet.
    public static let standard = RuleBook(rules: [
        SportRules(id: "wing-foil", version: "1.0", sport: .wingFoiling,
                   preferredWind: 7.2...12.5, acceptableWind: 5.5...15.5, maxGustSpread: 4.5,
                   maxPreferredWave: 1.6, maxAcceptableWave: 2.5, maxPreferredCurrent: 0.55),
        SportRules(id: "kitesurf", version: "1.0", sport: .kitesurfing,
                   preferredWind: 7.2...14.0, acceptableWind: 5.8...16.5, maxGustSpread: 4.5,
                   maxPreferredWave: 1.8, maxAcceptableWave: 2.8, maxPreferredCurrent: 0.8),
        SportRules(id: "windsurf", version: "1.0", sport: .windsurfing,
                   preferredWind: 7.7...15.0, acceptableWind: 6.0...18.0, maxGustSpread: 5.0,
                   maxPreferredWave: 2.2, maxAcceptableWave: 3.2, maxPreferredCurrent: 0.6),
        SportRules(id: "surf", version: "1.0", sport: .surfing,
                   preferredWind: 0...6.2, acceptableWind: 0...10.5, maxGustSpread: 4.0,
                   minPreferredWave: 0.8, maxPreferredWave: 2.6, maxAcceptableWave: 3.8,
                   minPreferredPeriod: 9, maxPreferredCurrent: 0.8, prefersLightWind: true, needsWaves: true),
        SportRules(id: "sup", version: "1.0", sport: .paddleboarding,
                   preferredWind: 0...4.5, acceptableWind: 0...6.7, maxGustSpread: 2.5,
                   maxPreferredWave: 0.5, maxAcceptableWave: 0.9, maxPreferredCurrent: 0.45, prefersLightWind: true),
        SportRules(id: "sail", version: "1.0", sport: .sailing,
                   preferredWind: 4.5...12.8, acceptableWind: 2.5...16.0, maxGustSpread: 5.5,
                   maxPreferredWave: 2.0, maxAcceptableWave: 3.0, maxPreferredCurrent: 1.0),
    ])
}
