import Foundation
import Testing
@testable import CoreUtil

@Suite("Formatters")
struct FormattersTests {
    private let locale = Locale(identifier: "en_US")

    @Test func metricDistance() {
        #expect(Formatters.distance(meters: 12_345, units: .metric, locale: locale) == "12.3 km")
    }

    @Test func imperialSpeed() {
        // 10 m/s ≈ 22.4 mph
        #expect(Formatters.speed(metersPerSecond: 10, units: .imperial, locale: locale) == "22 mph")
    }

    @Test func shortAndLongDurations() {
        #expect(Formatters.duration(.seconds(125)) == "2:05")
        #expect(Formatters.duration(.seconds(3723)) == "1:02:03")
    }
}
