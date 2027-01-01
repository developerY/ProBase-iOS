import Foundation
import Testing
@testable import SeaCatzModel

private let now = Date(timeIntervalSince1970: 1_800_000_000)
private let goodWing = ConditionsReport(
    spot: Spot.featured[0], fetchedAt: now, timeZoneID: "UTC",
    current: Conditions(time: now, windSpeed: 9, windGust: 11, windDirection: 270, waveHeight: 1.0, currentSpeed: 0.3),
    hourly: [], hasMarineData: true, gridLatitude: 36, gridLongitude: -5.6)

private func alert(_ severity: AlertSeverity, _ summary: String = "Small Craft Advisory") -> OfficialAlert {
    OfficialAlert(summary: summary, source: "National Weather Service", severity: severity,
                  detailsURL: URL(string: "https://example.com/\(summary.hashValue)")!)
}

@Suite("Official alerts")
struct AlertTests {
    let assessor = Assessor()

    @Test func noAlertsLeaveTheMatchAlone() {
        let result = assessor.assess(goodWing, sport: .wingFoiling, now: now, alerts: [])
        #expect(result.match == .good)
        #expect(!result.reasonsAgainst.contains { $0.hasPrefix("Official alert") })
    }

    @Test(arguments: [AlertSeverity.minor, .moderate, .unknown])
    func anyAlertCapsAGoodMatchAtMixed(_ severity: AlertSeverity) {
        let result = assessor.assess(goodWing, sport: .wingFoiling, now: now, alerts: [alert(severity)])
        #expect(result.match == .mixed)
        #expect(result.reasonsAgainst.first == "Official alert: Small Craft Advisory, from National Weather Service.")
        #expect(!result.headline.localizedCaseInsensitiveContains("good"))
    }

    @Test(arguments: [AlertSeverity.severe, .extreme])
    func seriousAlertsMakeItPoor(_ severity: AlertSeverity) {
        let result = assessor.assess(goodWing, sport: .wingFoiling, now: now, alerts: [alert(severity, "Gale Warning")])
        #expect(result.match == .poor)
        #expect(result.headline == "Poor match for wing foiling")
    }

    @Test func alertsNeverRaiseAMatch() {
        var calm = goodWing
        calm.current.windSpeed = 2
        calm.current.windGust = 3
        let result = assessor.assess(calm, sport: .wingFoiling, now: now, alerts: [alert(.minor)])
        #expect(result.match == .poor)
    }

    @Test func alertsAreListedEvenWithoutRules() {
        let result = assessor.assess(goodWing, sport: .parawing, now: now, alerts: [alert(.severe)])
        #expect(result.match == .noRules)
        #expect(result.reasonsAgainst.contains { $0.hasPrefix("Official alert") })
    }

    @Test func statusSortsMostSeriousFirstAndDropsDuplicates() {
        let status = AlertStatus.with([alert(.minor, "A"), alert(.extreme, "B"), alert(.minor, "A")], checkedAt: now)
        #expect(status.alerts.map(\.summary) == ["B", "A"])
        #expect(AlertStatus.with([], checkedAt: now) == .noneIssued(checkedAt: now))
    }

    @Test func statusGoesStale() {
        let status = AlertStatus.noneIssued(checkedAt: now)
        #expect(!status.isStale(at: now.addingTimeInterval(10 * 60)))
        #expect(status.isStale(at: now.addingTimeInterval(30 * 60)))
        #expect(AlertStatus.unavailable.isStale(at: now))
    }
}
