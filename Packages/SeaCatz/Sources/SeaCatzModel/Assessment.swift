import Foundation

/// How well conditions suit a sport. Never a statement that conditions are safe.
public enum Match: String, Sendable, Comparable {
    case good, mixed, poor, notEnoughData, noRules

    public var name: String {
        switch self {
        case .good: "Good Match"
        case .mixed: "Mixed"
        case .poor: "Poor Match"
        case .notEnoughData: "Not Enough Data"
        case .noRules: "No Rules Yet"
        }
    }

    /// Orders matches from worst to best; data problems sort lowest.
    private var rank: Int {
        switch self {
        case .good: 3
        case .mixed: 2
        case .poor: 1
        case .notEnoughData, .noRules: 0
        }
    }

    /// Whether the match comes from rules and readings, rather than missing data or rules.
    public var isRated: Bool { rank > 0 }

    public static func < (lhs: Match, rhs: Match) -> Bool { lhs.rank < rhs.rank }
}

/// How one reading counts toward a match.
public enum Rating: String, Sendable {
    /// Inside the sport's preferred range.
    case preferred
    /// Fine, though not ideal.
    case fine
    /// Worth keeping an eye on.
    case watch
    /// Rules the session out.
    case limiting
    /// No reading.
    case missing
}

/// One of the systems that feeds a match.
public enum FactorKind: String, CaseIterable, Sendable, Identifiable {
    case wind, waves, tide, current, weather, water, outlook

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .wind: "Wind"
        case .waves: "Waves"
        case .tide: "Tide"
        case .current: "Current"
        case .weather: "Weather"
        case .water: "Water"
        case .outlook: "Outlook"
        }
    }

    public var symbol: String {
        switch self {
        case .wind: "wind"
        case .waves: "water.waves"
        case .tide: "arrow.up.and.down"
        case .current: "arrow.right.to.line"
        case .weather: "cloud.sun.fill"
        case .water: "thermometer.medium"
        case .outlook: "calendar.badge.clock"
        }
    }
}

/// How one system counted, with a short status and a sentence of detail.
public struct Factor: Hashable, Sendable, Identifiable {
    public var kind: FactorKind
    public var status: String
    public var rating: Rating
    public var detail: String

    public var id: FactorKind { kind }
}

/// Where conditions are heading over the forecast period.
public enum Outlook: String, Sendable {
    case improving, worsening, steady, changeable, unknown

    public var name: String {
        switch self {
        case .improving: "Improving"
        case .worsening: "Getting Worse"
        case .steady: "Steady"
        case .changeable: "Changeable"
        case .unknown: "Unknown"
        }
    }
}

/// A sport match for a spot right now, with the reasons behind it.
public struct Assessment: Hashable, Sendable {
    public var sport: Sport
    public var match: Match
    public var headline: String
    public var summary: String
    /// Readings that help.
    public var reasonsFor: [String]
    /// Readings that hold the match back, and readings that are missing.
    public var reasonsAgainst: [String]
    public var factors: [Factor]
    public var outlook: Outlook
    /// The longest stretch of good-match hours ahead.
    public var bestWindow: DateInterval?
    /// Which rules produced the match, such as "wing-foil 1.0".
    public var rulesLabel: String?
}

/// Matches conditions against a sport's rules. Deterministic: the same readings and rules always
/// give the same answer, and every answer lists its reasons.
public struct Assessor: Sendable {
    public var ruleBook: RuleBook

    public init(ruleBook: RuleBook = .standard) {
        self.ruleBook = ruleBook
    }

    /// The match for one hour, used for the forecast timeline and outlook.
    public func match(_ hour: Conditions, for sport: Sport) -> Match {
        guard let rules = ruleBook.rules(for: sport) else { return .noRules }
        return match(hour, rules: rules)
    }

    private func match(_ hour: Conditions, rules: SportRules) -> Match {
        guard let wind = hour.windSpeed else { return .notEnoughData }
        if rules.needsWaves && hour.waveHeight == nil { return .notEnoughData }
        let wave = hour.waveHeight
        if !rules.acceptableWind.contains(wind) || (wave ?? 0) > rules.maxAcceptableWave || hour.hasStormRisk {
            return .poor
        }
        let gusty = (hour.windGust ?? wind) - wind > rules.maxGustSpread
        let waveOK: Bool
        if let wave {
            let periodOK = rules.minPreferredPeriod == 0 || (hour.wavePeriod ?? 0) >= rules.minPreferredPeriod
            waveOK = wave >= rules.minPreferredWave && wave <= rules.maxPreferredWave && periodOK
        } else {
            waveOK = true
        }
        return rules.preferredWind.contains(wind) && waveOK && !gusty ? .good : .mixed
    }

    /// The full match for a spot right now, looking `hours` ahead for the outlook and best window.
    ///
    /// Official alerts in effect lower the match: any alert caps it at Mixed, and a severe or
    /// extreme alert makes it Poor. No alert never raises a match.
    public func assess(
        _ report: ConditionsReport, sport: Sport, now: Date, hours: Int = 24, units: UnitPreferences = UnitPreferences(),
        alerts: [OfficialAlert] = []
    ) -> Assessment {
        let base = assessReport(report, sport: sport, now: now, upcoming: report.upcoming(hours: hours, from: now), units: units)
        return Self.applying(alerts, to: base)
    }

    /// Adds each alert as a reason, and lowers the match for alerts in effect.
    static func applying(_ alerts: [OfficialAlert], to assessment: Assessment) -> Assessment {
        guard !alerts.isEmpty else { return assessment }
        var result = assessment
        let reasons = alerts.map { alert in
            "Official alert: \(alert.summary), from \(alert.source)."
        }
        result.reasonsAgainst.insert(contentsOf: reasons, at: 0)
        guard assessment.match.isRated else { return result }
        let sport = assessment.sport.phrase
        if alerts.contains(where: { $0.severity.isSerious }) {
            result.match = .poor
            result.headline = "Poor match for \(sport)"
            result.summary = "A serious official alert is in effect here. Read it before you decide anything."
        } else if assessment.match == .good {
            result.match = .mixed
            result.headline = "Mixed conditions for \(sport)"
            result.summary = "An official alert is in effect here. Read it before you go."
        }
        return result
    }

    private func assessReport(
        _ report: ConditionsReport, sport: Sport, now: Date, upcoming: [Conditions], units: UnitPreferences
    ) -> Assessment {
        let c = report.current
        let tide = report.tide(at: now)
        let informational = informationalFactors(report, tide: tide, units: units)

        guard let rules = ruleBook.rules(for: sport) else {
            return Assessment(
                sport: sport, match: .noRules,
                headline: "No \(sport.phrase) rules yet",
                summary: "SeaCatz doesn't have reviewed rules for \(sport.phrase) yet. Check the wind, waves and current yourself.",
                reasonsFor: [], reasonsAgainst: ["There are no reviewed rules for \(sport.phrase)."],
                factors: informational.allFactors, outlook: .unknown, bestWindow: nil, rulesLabel: nil)
        }
        let rulesLabel = "\(rules.id) \(rules.version)"

        guard let wind = c.windSpeed, !(rules.needsWaves && c.waveHeight == nil) else {
            var missing: [String] = []
            if c.windSpeed == nil { missing.append("Wind speed isn't available.") }
            if rules.needsWaves && c.waveHeight == nil { missing.append("Wave height isn't available, and \(sport.phrase) needs it.") }
            return Assessment(
                sport: sport, match: .notEnoughData, headline: "Not enough data",
                summary: "Readings that \(sport.phrase) needs are missing. Check the conditions that are available.",
                reasonsFor: [], reasonsAgainst: missing, factors: informational.allFactors,
                outlook: .unknown, bestWindow: nil, rulesLabel: rulesLabel)
        }

        var reasonsFor: [String] = []
        var reasonsAgainst: [String] = []
        var poor = false
        var mixed = false

        // Wind
        let direction = c.windDirection.map { " from the \(Compass.point($0))" } ?? ""
        let windFactor: Factor
        if rules.preferredWind.contains(wind) {
            reasonsFor.append("Wind \(units.speed(wind))\(direction) is in the \(units.speedRange(rules.preferredWind)) range for \(sport.phrase).")
            windFactor = Factor(kind: .wind, status: "Preferred", rating: .preferred, detail: "\(units.speed(wind))\(direction)")
        } else if rules.acceptableWind.contains(wind) {
            mixed = true
            let side = wind < rules.preferredWind.lowerBound ? "light" : "strong"
            reasonsAgainst.append("Wind \(units.speed(wind)) is on the \(side) side of the \(units.speedRange(rules.preferredWind)) range.")
            windFactor = Factor(kind: .wind, status: side == "light" ? "A Bit Light" : "A Bit Strong", rating: .watch, detail: "\(units.speed(wind))\(direction)")
        } else {
            poor = true
            let side = wind < rules.acceptableWind.lowerBound ? "too light" : "too strong"
            reasonsAgainst.append("Wind \(units.speed(wind)) is \(side) for \(sport.phrase).")
            windFactor = Factor(kind: .wind, status: side == "too light" ? "Too Light" : "Too Strong", rating: .limiting, detail: "\(units.speed(wind))\(direction)")
        }
        if let gust = c.windGust, gust - wind > rules.maxGustSpread {
            mixed = true
            reasonsAgainst.append("Gusts to \(units.speed(gust)) make the wind unsteady.")
        }

        // Waves
        let waveFactor: Factor
        if let wave = c.waveHeight {
            let period = c.wavePeriod.map { " at \(Int($0.rounded())) s" } ?? ""
            let detail = "\(units.height(wave))\(period)"
            if wave > rules.maxAcceptableWave {
                poor = true
                reasonsAgainst.append("Waves of \(units.height(wave)) are too big for \(sport.phrase).")
                waveFactor = Factor(kind: .waves, status: "Too Big", rating: .limiting, detail: detail)
            } else if wave < rules.minPreferredWave {
                mixed = true
                reasonsAgainst.append("Waves of \(units.height(wave)) are smaller than ideal.")
                waveFactor = Factor(kind: .waves, status: "Small", rating: .watch, detail: detail)
            } else if rules.minPreferredPeriod > 0, (c.wavePeriod ?? 0) < rules.minPreferredPeriod {
                mixed = true
                reasonsAgainst.append("A short wave period\(period) means weaker, choppier waves.")
                waveFactor = Factor(kind: .waves, status: "Short Period", rating: .watch, detail: detail)
            } else if wave <= rules.maxPreferredWave {
                if rules.needsWaves { reasonsFor.append("Waves of \(units.height(wave))\(period) suit \(sport.phrase).") }
                waveFactor = Factor(kind: .waves, status: rules.needsWaves ? "Preferred" : "Manageable",
                                    rating: rules.needsWaves ? .preferred : .fine, detail: detail)
            } else {
                mixed = true
                reasonsAgainst.append("Waves of \(units.height(wave)) are on the big side.")
                waveFactor = Factor(kind: .waves, status: "Choppy", rating: .watch, detail: detail)
            }
        } else {
            reasonsAgainst.append("Wave height isn't available.")
            waveFactor = Factor(kind: .waves, status: "Missing", rating: .missing, detail: "No wave data for this spot")
        }

        // Current
        let currentFactor: Factor
        if let current = c.currentSpeed {
            let toward = c.currentDirection.map { " toward the \(Compass.point($0))" } ?? ""
            if current > rules.maxPreferredCurrent {
                reasonsAgainst.append("A \(units.speed(current)) current\(toward) will push you downstream.")
                if rules.prefersLightWind { poor = true }
                currentFactor = Factor(kind: .current, status: rules.prefersLightWind ? "Strong Drift" : "Watch Drift",
                                       rating: rules.prefersLightWind ? .limiting : .watch, detail: "\(units.speed(current))\(toward)")
            } else {
                currentFactor = Factor(kind: .current, status: "Moderate", rating: .fine, detail: "\(units.speed(current))\(toward)")
            }
        } else {
            currentFactor = Factor(kind: .current, status: "Missing", rating: .missing, detail: "No current data for this spot")
        }

        // Weather
        var weatherFactor = informational.weather
        if c.hasStormRisk {
            poor = true
            reasonsAgainst.append("Thunderstorms are reported. Stay off the water when there's lightning.")
            weatherFactor.status = "Storm Risk"
            weatherFactor.rating = .limiting
        }

        let overall: Match = poor ? .poor : (mixed ? .mixed : .good)

        // Outlook and best window
        let hourly = upcoming.map { (hour: $0, match: match($0, rules: rules)) }
        let outlook = Self.outlook(hourly.map(\.match))
        let bestWindow = Self.bestWindow(hourly)
        let outlookFactor: Factor = switch outlook {
        case .improving: Factor(kind: .outlook, status: outlook.name, rating: .preferred, detail: "Conditions get better for \(sport.phrase) later")
        case .worsening: Factor(kind: .outlook, status: outlook.name, rating: .watch, detail: "Conditions get worse for \(sport.phrase) later")
        case .steady: Factor(kind: .outlook, status: outlook.name, rating: .fine, detail: "Little change expected")
        case .changeable: Factor(kind: .outlook, status: outlook.name, rating: .watch, detail: "Conditions go up and down")
        case .unknown: Factor(kind: .outlook, status: "Not Enough Forecast", rating: .missing, detail: "Too few forecast hours")
        }

        let headline: String = switch overall {
        case .good: "Good match for \(sport.phrase)"
        case .mixed: "Mixed conditions for \(sport.phrase)"
        default: "Poor match for \(sport.phrase)"
        }
        let summary: String = switch overall {
        case .good: "Wind and water are in the preferred ranges. This is a match, not a safety check."
        case .mixed: "Some readings are outside the preferred ranges. Check the reasons before you go."
        default: "At least one reading rules out a comfortable session right now."
        }

        return Assessment(
            sport: sport, match: overall, headline: headline, summary: summary,
            reasonsFor: reasonsFor, reasonsAgainst: reasonsAgainst,
            factors: [windFactor, waveFactor, informational.tide, currentFactor, weatherFactor, informational.water, outlookFactor],
            outlook: outlook, bestWindow: bestWindow, rulesLabel: rulesLabel)
    }

    /// Tide, weather and water factors, which describe conditions without changing the match.
    private func informationalFactors(_ report: ConditionsReport, tide: Tide?, units: UnitPreferences)
        -> (tide: Factor, weather: Factor, water: Factor, allFactors: [Factor])
    {
        let c = report.current
        let tideFactor = tide.map {
            Factor(kind: .tide, status: $0.phase.name, rating: .fine, detail: "\(units.height($0.level)) from mean sea level")
        } ?? Factor(kind: .tide, status: "Missing", rating: .missing, detail: "No tide data for this spot")
        let weatherFactor: Factor
        if let code = c.weatherCode {
            let temperature = c.airTemperature.map { ", \(units.temperature($0))" } ?? ""
            weatherFactor = Factor(kind: .weather, status: WeatherCode.name(code), rating: .fine, detail: "\(WeatherCode.name(code))\(temperature)")
        } else {
            weatherFactor = Factor(kind: .weather, status: "Missing", rating: .missing, detail: "No weather data")
        }
        let waterFactor = c.waterTemperature.map {
            Factor(kind: .water, status: units.temperature($0), rating: .fine, detail: "Sea surface temperature. No water quality data.")
        } ?? Factor(kind: .water, status: "Missing", rating: .missing, detail: "No water temperature or quality data")

        var all = [tideFactor, weatherFactor, waterFactor]
        if let wind = c.windSpeed {
            all.insert(Factor(kind: .wind, status: units.speed(wind), rating: .fine, detail: "No rules applied"), at: 0)
        }
        return (tideFactor, weatherFactor, waterFactor, all)
    }

    /// Compares each later hour with the first: better only, worse only, both, or neither.
    static func outlook(_ matches: [Match]) -> Outlook {
        let rated = matches.filter(\.isRated)
        guard rated.count >= 2, let first = rated.first else { return .unknown }
        let improves = rated.contains { $0 > first }
        let worsens = rated.contains { $0 < first }
        switch (improves, worsens) {
        case (true, true): return .changeable
        case (true, false): return .improving
        case (false, true): return .worsening
        case (false, false): return .steady
        }
    }

    /// The longest run of consecutive good-match hours. Ties go to the earliest.
    static func bestWindow(_ hours: [(hour: Conditions, match: Match)]) -> DateInterval? {
        var best: (start: Date, end: Date)?
        var runStart: Date?
        var previous: Date?
        for (hour, match) in hours {
            let continues = previous.map { hour.time.timeIntervalSince($0) <= 3600 } ?? false
            if match == .good {
                if runStart == nil || !continues { runStart = hour.time }
                let end = hour.time.addingTimeInterval(3600)
                if let start = runStart, best.map({ end.timeIntervalSince(start) > $0.end.timeIntervalSince($0.start) }) ?? true {
                    best = (start, end)
                }
            } else {
                runStart = nil
            }
            previous = hour.time
        }
        return best.map { DateInterval(start: $0.start, end: $0.end) }
    }
}
