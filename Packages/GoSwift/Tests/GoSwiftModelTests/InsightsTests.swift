import Foundation
import Testing
@testable import GoSwiftModel

@Suite("Reference limit")
struct ReferenceLimitTests {
    @Test func adultsGetAboutFivePointSevenPerKilogram() {
        #expect(ReferenceLimit.milligrams(weightKg: 60, ageGroup: .adult) == 340) // 342 rounded down to 5
        #expect(ReferenceLimit.milligrams(weightKg: 50, ageGroup: .adult) == 285)
    }

    @Test func limitsAreCapped() {
        #expect(ReferenceLimit.milligrams(weightKg: 100, ageGroup: .adult) == 400)
        #expect(ReferenceLimit.milligrams(weightKg: 80, ageGroup: .teen) == 100)
        #expect(ReferenceLimit.milligrams(weightKg: 30, ageGroup: .teen) == 75)
    }

    @Test func unlikelyWeightsGiveNoLimit() {
        #expect(ReferenceLimit.milligrams(weightKg: 5, ageGroup: .adult) == nil)
        #expect(ReferenceLimit.milligrams(weightKg: 400, ageGroup: .adult) == nil)
    }
}

@Suite("Week summary")
struct WeekSummaryTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2027, month: 3, day: day, hour: hour, minute: minute))!
    }

    @Test func countsDaysAndFindsTheUsualLastCaffeine() {
        let intakes = [
            Intake(kind: .caffeine, amount: 300, date: date(1, 8), source: "Coffee"),
            Intake(kind: .caffeine, amount: 200, date: date(1, 15), source: "Cold Brew"),   // over 400, last 3:00 PM
            Intake(kind: .water, amount: 2500, date: date(1, 12), source: "Water"),          // goal met
            Intake(kind: .caffeine, amount: 95, date: date(2, 9, 30), source: "Coffee"),     // last 9:30 AM
            Intake(kind: .water, amount: 1000, date: date(2, 12), source: "Water"),
            Intake(kind: .caffeine, amount: 63, date: date(3, 13), source: "Espresso"),      // last 1:00 PM
        ]
        let days = DayTotals.lastDays(7, intakes: intakes, now: date(7, 20), calendar: calendar)
        let summary = WeekSummary(days: days, intakes: intakes, dailyLimitMg: 400, waterGoalMl: 2000, calendar: calendar)
        #expect(summary.daysLogged == 3)
        #expect(summary.daysOverLimit == 1)
        #expect(summary.daysWaterGoalMet == 1)
        #expect(summary.typicalLastCaffeineMinute == 13 * 60) // the median of 9:30, 1:00 and 3:00
    }

    @Test func emptyWeek() {
        let days = DayTotals.lastDays(7, intakes: [], now: date(7, 20), calendar: calendar)
        let summary = WeekSummary(days: days, intakes: [], dailyLimitMg: 400, waterGoalMl: 2000, calendar: calendar)
        #expect(summary.daysLogged == 0)
        #expect(summary.typicalLastCaffeineMinute == nil)
    }
}

@Suite("CSV export")
struct LogExportTests {
    @Test func writesOneRowPerDrinkOldestFirst() {
        let early = Date(timeIntervalSince1970: 1_800_000_000)
        let csv = LogExport.csv([
            Intake(kind: .water, amount: 500, date: early.addingTimeInterval(60), source: "Water"),
            Intake(kind: .caffeine, amount: 95.5, date: early, source: "Coffee, \"large\""),
        ])
        let lines = csv.split(separator: "\n").map(String.init)
        #expect(lines.count == 3)
        #expect(lines[0] == "date,type,amount,unit,drink")
        #expect(lines[1].hasSuffix(",caffeine,95.5,mg,\"Coffee, \"\"large\"\"\""))
        #expect(lines[2].hasSuffix(",water,500,mL,Water"))
        #expect(lines[1].hasPrefix("2027-01-15T"))
    }
}
