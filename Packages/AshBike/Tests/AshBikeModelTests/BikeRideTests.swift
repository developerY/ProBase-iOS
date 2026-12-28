import Foundation
import Testing
@testable import AshBikeModel

@Suite("BikeRide")
struct BikeRideTests {
    @Test func durationIsEndMinusStart() {
        let start = Date(timeIntervalSince1970: 0)
        let ride = BikeRide(startTime: start, endTime: start.addingTimeInterval(90),
                            totalDistance: 0, averageSpeed: 0, maxSpeed: 0)
        #expect(ride.duration == .seconds(90))
    }

    @Test func negativeDurationClampsToZero() {
        let start = Date(timeIntervalSince1970: 100)
        let ride = BikeRide(startTime: start, endTime: start.addingTimeInterval(-10),
                            totalDistance: 0, averageSpeed: 0, maxSpeed: 0)
        #expect(ride.duration == .zero)
    }
}
