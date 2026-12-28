import Foundation
import Testing
@testable import AshBikeModel

@Suite("RideProfile")
struct RideProfileTests {
    private func ride(pointCount: Int) -> BikeRide {
        let start = Date(timeIntervalSince1970: 0)
        let locations = (0..<pointCount).map { i in
            LocationPoint(latitude: Double(i) * 0.0001, longitude: 0, altitude: 100 + Double(i),
                          timestamp: start.addingTimeInterval(Double(i)), speed: 5)
        }
        return BikeRide(startTime: start, endTime: start.addingTimeInterval(Double(pointCount)),
                        totalDistance: 0, averageSpeed: 0, maxSpeed: 0, locations: locations)
    }

    @Test func emptyRideHasNoProfile() {
        #expect(ride(pointCount: 0).profile().isEmpty)
    }

    @Test func distanceAccumulatesAlongTrack() {
        let profile = ride(pointCount: 3).profile()
        #expect(profile.count == 3)
        #expect(profile[0].distance == 0)
        #expect(abs(profile[2].distance - 22.24) < 0.1)
        #expect(profile[2].altitude == 102)
    }

    @Test func longRidesAreThinnedButKeepTheEnds() {
        let full = ride(pointCount: 1_000)
        let profile = full.profile(maxSamples: 100)
        #expect(profile.count == 100)
        #expect(profile.first?.distance == 0)
        #expect(profile.last?.altitude == 1_099)
    }
}
