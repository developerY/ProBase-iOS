import Foundation
import Testing
@testable import AshBikeModel

@Suite("RideMonth")
struct RideMonthTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func ride(_ year: Int, _ month: Int, _ day: Int, meters: Double, minutes: Double) -> BikeRide {
        let start = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 9))!
        return BikeRide(startTime: start, endTime: start.addingTimeInterval(minutes * 60),
                        totalDistance: meters, averageSpeed: 0, maxSpeed: 0)
    }

    @Test func groupsByMonthNewestFirst() {
        let rides = [
            ride(2026, 11, 30, meters: 1_000, minutes: 10),
            ride(2026, 12, 2, meters: 5_000, minutes: 20),
            ride(2026, 12, 20, meters: 3_000, minutes: 15),
        ]
        let months = RideMonth.group(rides, calendar: calendar)

        #expect(months.count == 2)
        #expect(calendar.component(.month, from: months[0].start) == 12)
        #expect(months[0].rides.map(\.totalDistance) == [3_000, 5_000])
        #expect(months[1].rides.count == 1)
    }

    @Test func totalsDistanceAndTime() {
        let months = RideMonth.group([
            ride(2026, 12, 2, meters: 5_000, minutes: 20),
            ride(2026, 12, 20, meters: 3_000, minutes: 15),
        ], calendar: calendar)

        #expect(months[0].totalDistance == 8_000)
        #expect(months[0].totalDuration == .seconds(35 * 60))
    }

    @Test func noRidesNoMonths() {
        #expect(RideMonth.group([], calendar: calendar).isEmpty)
    }
}
