import Foundation

/// What was logged.
public enum IntakeKind: String, Codable, Sendable {
    /// Amount in milligrams.
    case caffeine
    /// Amount in milliliters.
    case water
}

/// One drink logged at a time: caffeine in mg or water in ml.
public struct Intake: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var kind: IntakeKind
    public var amount: Double
    public var date: Date
    /// "Espresso", "Water" and so on.
    public var source: String

    public init(id: UUID = UUID(), kind: IntakeKind, amount: Double, date: Date = .now, source: String) {
        self.id = id
        self.kind = kind
        self.amount = max(0, amount)
        self.date = date
        self.source = source
    }
}

/// Personal caffeine settings. The defaults follow common guidance for healthy adults.
public struct CaffeineSettings: Equatable, Sendable {
    /// How long it takes the body to clear half the caffeine. Typically 3–7 hours.
    public var halfLifeHours: Double
    /// 400 mg a day is the usual upper guideline for healthy adults.
    public var dailyLimitMg: Double
    /// Below this much caffeine on board, sleep is less likely to be disturbed.
    public var sleepThresholdMg: Double

    public init(halfLifeHours: Double = 5, dailyLimitMg: Double = 400, sleepThresholdMg: Double = 50) {
        self.halfLifeHours = min(max(halfLifeHours, 1), 12)
        self.dailyLimitMg = max(dailyLimitMg, 1)
        self.sleepThresholdMg = max(sleepThresholdMg, 1)
    }

    public var halfLife: TimeInterval { halfLifeHours * 3600 }
}

/// Estimates caffeine on board with first-order elimination: each dose halves every half-life.
/// A wellness estimate, not a measurement; people differ a lot.
public enum Caffeine {
    /// Amounts under this are treated as gone.
    public static let negligibleMg = 1.0

    /// Milligrams still in the body at `date`. Doses after `date` don't count.
    public static func onBoard(_ intakes: [Intake], at date: Date = .now, halfLife: TimeInterval) -> Double {
        let total = intakes.reduce(0.0) { sum, intake in
            guard intake.kind == .caffeine, intake.date <= date else { return sum }
            let halfLives = date.timeIntervalSince(intake.date) / halfLife
            return halfLives > 12 ? sum : sum + intake.amount * pow(0.5, halfLives)
        }
        return total < negligibleMg ? 0 : total
    }

    /// How long until `current` mg falls to `threshold` mg. Zero if it's already there.
    public static func timeToReach(_ threshold: Double, from current: Double, halfLife: TimeInterval) -> TimeInterval {
        guard current > threshold, threshold > 0 else { return 0 }
        return log2(current / threshold) * halfLife
    }

    /// When caffeine on board drops below the sleep threshold, or `nil` if it already has.
    public static func sleepReady(_ intakes: [Intake], at date: Date = .now, settings: CaffeineSettings) -> Date? {
        let current = onBoard(intakes, at: date, halfLife: settings.halfLife)
        let wait = timeToReach(settings.sleepThresholdMg, from: current, halfLife: settings.halfLife)
        return wait > 0 ? date.addingTimeInterval(wait) : nil
    }

    /// Caffeine on board over time, for a chart.
    public static func curve(_ intakes: [Intake], from start: Date, to end: Date, step: TimeInterval = 900,
                             halfLife: TimeInterval) -> [(date: Date, mg: Double)] {
        guard end > start, step > 0 else { return [] }
        return stride(from: start.timeIntervalSinceReferenceDate, through: end.timeIntervalSinceReferenceDate, by: step).map {
            let date = Date(timeIntervalSinceReferenceDate: $0)
            return (date, onBoard(intakes, at: date, halfLife: halfLife))
        }
    }
}

/// Totals for one calendar day.
public struct DayTotals: Identifiable, Equatable, Sendable {
    public var id: Date { day }
    public let day: Date
    public let caffeineMg: Double
    public let waterMl: Double

    /// Totals for `day`, by the calendar's day boundaries.
    public init(day: Date, intakes: [Intake], calendar: Calendar = .current) {
        self.day = calendar.startOfDay(for: day)
        let today = intakes.filter { calendar.isDate($0.date, inSameDayAs: day) }
        caffeineMg = today.filter { $0.kind == .caffeine }.reduce(0) { $0 + $1.amount }
        waterMl = today.filter { $0.kind == .water }.reduce(0) { $0 + $1.amount }
    }

    /// The last `count` days, oldest first, ending today.
    public static func lastDays(_ count: Int, intakes: [Intake], now: Date = .now, calendar: Calendar = .current) -> [DayTotals] {
        (0..<count).reversed().compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: now).map { DayTotals(day: $0, intakes: intakes, calendar: calendar) }
        }
    }
}

/// A common drink and its typical caffeine. Real amounts vary by brand and brew.
public struct Drink: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let caffeineMg: Double
    public let systemImage: String

    public static let presets: [Drink] = [
        Drink(id: "espresso", name: String(localized: "Espresso"), caffeineMg: 63, systemImage: "cup.and.heat.waves.fill"),
        Drink(id: "double", name: String(localized: "Double Espresso"), caffeineMg: 126, systemImage: "cup.and.heat.waves.fill"),
        Drink(id: "coffee", name: String(localized: "Brewed Coffee"), caffeineMg: 95, systemImage: "mug.fill"),
        Drink(id: "coldbrew", name: String(localized: "Cold Brew"), caffeineMg: 200, systemImage: "takeoutbag.and.cup.and.straw.fill"),
        Drink(id: "latte", name: String(localized: "Latte"), caffeineMg: 77, systemImage: "cup.and.saucer.fill"),
        Drink(id: "blacktea", name: String(localized: "Black Tea"), caffeineMg: 47, systemImage: "leaf.fill"),
        Drink(id: "greentea", name: String(localized: "Green Tea"), caffeineMg: 28, systemImage: "leaf"),
        Drink(id: "energy", name: String(localized: "Energy Drink"), caffeineMg: 80, systemImage: "bolt.fill"),
        Drink(id: "cola", name: String(localized: "Cola"), caffeineMg: 34, systemImage: "bubbles.and.sparkles.fill"),
        Drink(id: "preworkout", name: String(localized: "Pre-Workout"), caffeineMg: 200, systemImage: "figure.run"),
    ]
}

/// Milliliters or US fluid ounces, for showing and entering water.
public enum VolumeUnit: String, CaseIterable, Identifiable, Sendable {
    case milliliters, ounces

    public var id: String { rawValue }
    public static let mlPerOunce = 29.5735

    /// The person's locale default: ounces in the US, milliliters elsewhere.
    public static var localeDefault: VolumeUnit {
        Locale.current.measurementSystem == .us ? .ounces : .milliliters
    }

    public var symbol: String { self == .milliliters ? "mL" : "oz" }

    public func fromMilliliters(_ ml: Double) -> Double { self == .milliliters ? ml : ml / Self.mlPerOunce }
    public func toMilliliters(_ value: Double) -> Double { self == .milliliters ? value : value * Self.mlPerOunce }

    /// "500 mL" or "17 oz", rounded for reading.
    public func format(_ ml: Double) -> String {
        let value = fromMilliliters(ml)
        return "\(Int(value.rounded()).formatted()) \(symbol)"
    }

    /// Quick-add sizes: a glass, a bottle and a big bottle.
    public var quickAmounts: [Double] {
        self == .milliliters ? [250, 500, 750] : [8, 16, 24]
    }

    /// The goal choice nearest to `ml`, in milliliters, so every screen shows the same goal
    /// as the Settings picker after switching units.
    public func snappedGoalMl(_ ml: Double) -> Double {
        let value = fromMilliliters(ml)
        let nearest = goalChoices.min { abs($0 - value) < abs($1 - value) } ?? value
        return toMilliliters(nearest)
    }

    /// Goal choices, in this unit.
    public var goalChoices: [Double] {
        self == .milliliters ? [1500, 2000, 2500, 3000, 3500, 4000] : [48, 64, 80, 96, 112, 128]
    }
}

public enum GoSwiftSettingsKeys {
    public static let halfLifeHours = "goswift.halfLifeHours"
    public static let dailyLimitMg = "goswift.dailyLimitMg"
    public static let sleepThresholdMg = "goswift.sleepThresholdMg"
    /// Daily water goal, always stored in milliliters.
    public static let waterGoalMl = "goswift.waterGoalMl"
    public static let volumeUnit = "goswift.volumeUnit"
    public static let healthSync = "goswift.healthSync"
    public static let acceptedDisclaimer = "goswift.acceptedDisclaimer"
}
