import Foundation
import Testing
@testable import GoSwiftModel

struct CaffeineTests {
    let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    let halfLife: TimeInterval = 5 * 3600

    @Test func halvesEveryHalfLife() {
        let dose = [Intake(kind: .caffeine, amount: 200, date: start, source: "Cold Brew")]
        #expect(Caffeine.onBoard(dose, at: start, halfLife: halfLife) == 200)
        #expect(abs(Caffeine.onBoard(dose, at: start.addingTimeInterval(halfLife), halfLife: halfLife) - 100) < 0.001)
        #expect(abs(Caffeine.onBoard(dose, at: start.addingTimeInterval(2 * halfLife), halfLife: halfLife) - 50) < 0.001)
    }

    @Test func ignoresWaterFutureDosesAndOldDoses() {
        let intakes = [
            Intake(kind: .water, amount: 500, date: start, source: "Water"),
            Intake(kind: .caffeine, amount: 95, date: start.addingTimeInterval(3600), source: "Coffee"),
            Intake(kind: .caffeine, amount: 100, date: start.addingTimeInterval(-13 * halfLife), source: "Old"),
        ]
        #expect(Caffeine.onBoard(intakes, at: start, halfLife: halfLife) == 0)
    }

    @Test func dosesAddUp() {
        let intakes = [
            Intake(kind: .caffeine, amount: 100, date: start, source: "A"),
            Intake(kind: .caffeine, amount: 100, date: start.addingTimeInterval(halfLife), source: "B"),
        ]
        #expect(abs(Caffeine.onBoard(intakes, at: start.addingTimeInterval(halfLife), halfLife: halfLife) - 150) < 0.001)
    }

    @Test func sleepReadyIsWhenItFallsBelowThreshold() throws {
        let settings = CaffeineSettings(halfLifeHours: 5, sleepThresholdMg: 50)
        let dose = [Intake(kind: .caffeine, amount: 200, date: start, source: "Cold Brew")]
        let ready = try #require(Caffeine.sleepReady(dose, at: start, settings: settings))
        // 200 → 50 mg is two half-lives.
        #expect(abs(ready.timeIntervalSince(start) - 2 * halfLife) < 1)
        #expect(Caffeine.sleepReady(dose, at: start.addingTimeInterval(3 * halfLife), settings: settings) == nil)
    }

    @Test func settingsAreClamped() {
        let settings = CaffeineSettings(halfLifeHours: 40, dailyLimitMg: -5, sleepThresholdMg: 0)
        #expect(settings.halfLifeHours == 12)
        #expect(settings.dailyLimitMg == 1)
        #expect(settings.sleepThresholdMg == 1)
    }

    @Test func curveCoversTheRange() {
        let points = Caffeine.curve([], from: start, to: start.addingTimeInterval(3600), step: 900, halfLife: halfLife)
        #expect(points.count == 5)
        #expect(points.allSatisfy { $0.mg == 0 })
    }
}

struct DayTotalsTests {
    @Test func totalsByDayOldestFirst() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 12)))
        let yesterday = now.addingTimeInterval(-86_400)
        let intakes = [
            Intake(kind: .caffeine, amount: 95, date: now, source: "Coffee"),
            Intake(kind: .water, amount: 500, date: now, source: "Water"),
            Intake(kind: .water, amount: 250, date: yesterday, source: "Water"),
        ]
        let days = DayTotals.lastDays(3, intakes: intakes, now: now, calendar: calendar)
        #expect(days.count == 3)
        #expect(days.last?.caffeineMg == 95)
        #expect(days.last?.waterMl == 500)
        #expect(days[1].waterMl == 250)
        #expect(days.first?.waterMl == 0)
    }
}

struct VolumeUnitTests {
    @Test func convertsAndFormats() {
        #expect(VolumeUnit.ounces.toMilliliters(1) == VolumeUnit.mlPerOunce)
        #expect(abs(VolumeUnit.ounces.fromMilliliters(VolumeUnit.ounces.toMilliliters(16)) - 16) < 0.0001)
        #expect(VolumeUnit.milliliters.toMilliliters(500) == 500)
        #expect(VolumeUnit.ounces.format(473.176).hasSuffix("16 oz"))
    }

    @Test func goalSnapsToThePickerChoice() {
        // 2,000 mL is about 67.6 oz; the ounce picker offers 64.
        #expect(abs(VolumeUnit.ounces.snappedGoalMl(2000) - 64 * VolumeUnit.mlPerOunce) < 0.001)
        #expect(VolumeUnit.milliliters.snappedGoalMl(2000) == 2000)
    }

    @Test func negativeAmountsBecomeZero() {
        #expect(Intake(kind: .water, amount: -3, source: "Water").amount == 0)
    }
}
