import Foundation

/// An informational daily caffeine limit from body weight. Not medical advice.
///
/// Adults: about 5.7 mg per kg a day, never above 400 mg (the common guideline for healthy
/// adults: 400 mg for a 70 kg adult). Teens 16 and 17: 2.5 mg per kg, never above 100 mg.
public enum ReferenceLimit {
    public enum AgeGroup: String, CaseIterable, Identifiable, Sendable {
        case adult, teen

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .adult: String(localized: "Adult (18 or older)")
            case .teen: String(localized: "Teen (16 or 17)")
            }
        }

        var mgPerKg: Double { self == .adult ? 5.7 : 2.5 }
        var capMg: Double { self == .adult ? 400 : 100 }
    }

    public static let kgPerPound = 0.45359237
    /// Weights outside this range are treated as typos.
    public static let weightRangeKg: ClosedRange<Double> = 30...250

    /// The reference limit in mg, rounded down to a multiple of 5, or `nil` for an unlikely weight.
    public static func milligrams(weightKg: Double, ageGroup: AgeGroup) -> Double? {
        guard weightRangeKg.contains(weightKg) else { return nil }
        let raw = min(weightKg * ageGroup.mgPerKg, ageGroup.capMg)
        return (raw / 5).rounded(.down) * 5
    }
}

/// A week of habits, for History.
public struct WeekSummary: Equatable, Sendable {
    /// Days with any drink logged.
    public let daysLogged: Int
    /// Days over the caffeine limit.
    public let daysOverLimit: Int
    /// Days the water goal was reached.
    public let daysWaterGoalMet: Int
    /// The usual time of the day's last caffeine, as minutes after midnight, or `nil` with no caffeine.
    public let typicalLastCaffeineMinute: Int?

    /// - Parameters:
    ///   - days: The days to summarize, from `DayTotals.lastDays`.
    ///   - intakes: Every logged drink.
    public init(days: [DayTotals], intakes: [Intake], dailyLimitMg: Double, waterGoalMl: Double,
                calendar: Calendar = .current) {
        daysLogged = days.count { $0.caffeineMg > 0 || $0.waterMl > 0 }
        daysOverLimit = days.count { $0.caffeineMg > dailyLimitMg }
        daysWaterGoalMet = days.count { $0.waterMl > 0 && $0.waterMl >= waterGoalMl }

        // The median of each day's last caffeine time is steadier than an average.
        let lastTimes: [Int] = days.compactMap { day in
            intakes
                .filter { $0.kind == .caffeine && calendar.isDate($0.date, inSameDayAs: day.day) }
                .map(\.date)
                .max()
                .map { calendar.component(.hour, from: $0) * 60 + calendar.component(.minute, from: $0) }
        }.sorted()
        typicalLastCaffeineMinute = lastTimes.isEmpty ? nil : lastTimes[lastTimes.count / 2]
    }
}

/// The log as CSV, for exporting.
public enum LogExport {
    /// One row per drink, oldest first: date (ISO 8601), type, amount, unit, drink.
    public static func csv(_ intakes: [Intake]) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        var lines = ["date,type,amount,unit,drink"]
        for intake in intakes.sorted(by: { $0.date < $1.date }) {
            let unit = intake.kind == .caffeine ? "mg" : "mL"
            let amount = intake.amount.formatted(.number.precision(.fractionLength(0...1)).locale(Locale(identifier: "en_US_POSIX")).grouping(.never))
            lines.append([formatter.string(from: intake.date), intake.kind.rawValue, amount, unit, field(intake.source)].joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Quotes a field when it holds a comma, quote or line break.
    static func field(_ text: String) -> String {
        guard text.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return text }
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
