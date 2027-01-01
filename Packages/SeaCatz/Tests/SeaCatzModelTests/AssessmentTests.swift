import Foundation
import Testing
@testable import SeaCatzModel

private let start = Date(timeIntervalSince1970: 1_800_000_000)

private func report(_ current: Conditions, hourly: [Conditions] = []) -> ConditionsReport {
    ConditionsReport(spot: Spot.featured[0], fetchedAt: start, timeZoneID: "UTC", current: current,
                     hourly: hourly, hasMarineData: true, gridLatitude: 36, gridLongitude: -5.6)
}

private func hour(_ offset: Int, wind: Double, wave: Double? = 0.8) -> Conditions {
    Conditions(time: start.addingTimeInterval(Double(offset) * 3600), windSpeed: wind, windGust: wind + 2, waveHeight: wave)
}

@Suite("Sport match")
struct AssessmentTests {
    let assessor = Assessor()

    @Test func preferredWindAndSmallWavesAreAGoodWingMatch() {
        let c = Conditions(time: start, windSpeed: 9, windGust: 11, windDirection: 270, waveHeight: 1.0, currentSpeed: 0.3)
        let result = assessor.assess(report(c), sport: .wingFoiling, now: start)
        #expect(result.match == .good)
        #expect(result.reasonsFor.contains { $0.contains("from the W") })
        #expect(result.rulesLabel == "wing-foil 1.0")
    }

    @Test func windBetweenPreferredAndAcceptableIsMixed() {
        let c = Conditions(time: start, windSpeed: 6, windGust: 7, waveHeight: 0.5)
        #expect(assessor.assess(report(c), sport: .wingFoiling, now: start).match == .mixed)
    }

    @Test func windOutsideAcceptableIsPoor() {
        let c = Conditions(time: start, windSpeed: 17, windGust: 19, waveHeight: 0.5)
        let result = assessor.assess(report(c), sport: .wingFoiling, now: start)
        #expect(result.match == .poor)
        #expect(result.factors.first { $0.kind == .wind }?.rating == .limiting)
    }

    @Test func gustyWindIsMixed() {
        let c = Conditions(time: start, windSpeed: 9, windGust: 15, waveHeight: 0.5)
        #expect(assessor.assess(report(c), sport: .wingFoiling, now: start).match == .mixed)
    }

    @Test func thunderstormsAreAlwaysPoor() {
        let c = Conditions(time: start, windSpeed: 9, windGust: 10, weatherCode: 95, waveHeight: 0.5)
        #expect(assessor.assess(report(c), sport: .wingFoiling, now: start).match == .poor)
    }

    @Test func surfingNeedsWaveData() {
        let c = Conditions(time: start, windSpeed: 2)
        let result = assessor.assess(report(c), sport: .surfing, now: start)
        #expect(result.match == .notEnoughData)
        #expect(!result.reasonsAgainst.isEmpty)
    }

    @Test func shortPeriodSurfIsMixedAndLongPeriodIsGood() {
        let short = Conditions(time: start, windSpeed: 2, windGust: 3, waveHeight: 1.5, wavePeriod: 6)
        let long = Conditions(time: start, windSpeed: 2, windGust: 3, waveHeight: 1.5, wavePeriod: 12)
        #expect(assessor.assess(report(short), sport: .surfing, now: start).match == .mixed)
        #expect(assessor.assess(report(long), sport: .surfing, now: start).match == .good)
    }

    @Test func strongCurrentRulesOutPaddleboardingButOnlyWarnsKiters() {
        let c = Conditions(time: start, windSpeed: 3, windGust: 4, waveHeight: 0.3, currentSpeed: 1.2)
        #expect(assessor.assess(report(c), sport: .paddleboarding, now: start).match == .poor)
        let kite = Conditions(time: start, windSpeed: 9, windGust: 10, waveHeight: 0.5, currentSpeed: 1.2)
        #expect(assessor.assess(report(kite), sport: .kitesurfing, now: start).match == .good)
    }

    @Test func parawingHasNoRules() {
        let c = Conditions(time: start, windSpeed: 9)
        let result = assessor.assess(report(c), sport: .parawing, now: start)
        #expect(result.match == .noRules)
        #expect(result.rulesLabel == nil)
    }

    @Test func missingWindIsNotEnoughData() {
        let c = Conditions(time: start, waveHeight: 1)
        #expect(assessor.assess(report(c), sport: .sailing, now: start).match == .notEnoughData)
    }

    @Test func bestWindowIsTheLongestRunOfGoodHours() {
        let hourly = [hour(0, wind: 3), hour(1, wind: 9), hour(2, wind: 3),
                      hour(3, wind: 9), hour(4, wind: 10), hour(5, wind: 11), hour(6, wind: 3)]
        let result = assessor.assess(report(hourly[0], hourly: hourly), sport: .wingFoiling, now: start)
        #expect(result.bestWindow?.start == start.addingTimeInterval(3 * 3600))
        #expect(abs((result.bestWindow?.duration ?? 0) - 3 * 3600) < 1)
    }

    @Test func outlook() {
        #expect(Assessor.outlook([.poor, .mixed, .good]) == .improving)
        #expect(Assessor.outlook([.good, .mixed]) == .worsening)
        #expect(Assessor.outlook([.good, .poor, .good, .good]) == .worsening)
        #expect(Assessor.outlook([.mixed, .good, .poor]) == .changeable)
        #expect(Assessor.outlook([.good, .good]) == .steady)
        #expect(Assessor.outlook([.good, .notEnoughData]) == .unknown)
    }

    @Test func headlinesNeverClaimSafety() {
        for sport in Sport.allCases {
            for wind in stride(from: 0.0, through: 20, by: 2.5) {
                let c = Conditions(time: start, windSpeed: wind, windGust: wind + 1, waveHeight: 1, wavePeriod: 10)
                let result = assessor.assess(report(c), sport: sport, now: start)
                let text = (result.headline + result.summary).lowercased()
                #expect(!text.contains("safe to"))
                #expect(!text.contains("all clear"))
            }
        }
    }
}

@Suite("Units, tide and samples")
struct ConditionsTests {
    @Test func unitsConvertFromStoredValues() {
        let knots = UnitPreferences()
        #expect(knots.speed(10) == "19 kn")
        let metric = UnitPreferences(speed: .metersPerSecond, height: .feet, temperature: .fahrenheit)
        #expect(metric.speed(5.25).hasPrefix("5"))
        #expect(metric.height(1) == "3.3 ft")
        #expect(metric.temperature(20) == "68°F")
    }

    @Test func compassPoints() {
        #expect(Compass.point(0) == "N")
        #expect(Compass.point(359) == "N")
        #expect(Compass.point(247) == "WSW")
        #expect(Compass.point(-90) == "W")
    }

    @Test func tideFindsPhaseAndNextTurns() {
        // Low at hour 0, high at hour 6, low at hour 12.
        let levels = (0...14).map { (start.addingTimeInterval(Double($0) * 3600), -cos(Double($0) / 12 * 2 * .pi)) }
        let rising = Tide(levels: levels, now: start.addingTimeInterval(2.5 * 3600))
        #expect(rising?.phase == .rising)
        #expect(rising?.nextHigh?.time == start.addingTimeInterval(6 * 3600))
        #expect(rising?.nextLow?.time == start.addingTimeInterval(12 * 3600))
        let falling = Tide(levels: levels, now: start.addingTimeInterval(8.5 * 3600))
        #expect(falling?.phase == .falling)
        #expect(Tide(levels: levels, now: start.addingTimeInterval(-3600)) == nil)
    }

    @Test func sampleReportHasAWeekOfHours() {
        let sample = ConditionsReport.sample(now: start)
        #expect(sample.hourly.count == 7 * 24)
        #expect(sample.tide(at: start) != nil)
        #expect(sample.upcoming(hours: 24, from: start).count == 24)
    }

    @Test func staleAfterTwentyMinutes() {
        let sample = report(Conditions(time: start))
        #expect(!sample.isStale(at: start.addingTimeInterval(10 * 60)))
        #expect(sample.isStale(at: start.addingTimeInterval(30 * 60)))
    }
}
