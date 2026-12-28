import Foundation
import Testing
@testable import AshBikeModel

@Suite("RideStats")
struct RideStatsTests {
    private let start = Date(timeIntervalSince1970: 1_000)

    /// One degree of latitude is ~111.2 km, so 0.0001° is ~11.1 m.
    private func point(_ seconds: Double, lat: Double, alt: Double? = nil,
                       speed: Double? = nil, accuracy: Double? = 5) -> LocationPoint {
        LocationPoint(latitude: lat, longitude: 0, altitude: alt,
                      timestamp: start.addingTimeInterval(seconds), speed: speed, accuracy: accuracy)
    }

    @Test func accumulatesDistance() {
        var stats = RideStats()
        stats.add(point(0, lat: 0))
        stats.add(point(2, lat: 0.0001))
        stats.add(point(4, lat: 0.0002))
        #expect(abs(stats.distance - 22.24) < 0.1)
        #expect(stats.points.count == 3)
    }

    @Test func rejectsInaccurateSamples() {
        var stats = RideStats()
        stats.add(point(0, lat: 0))
        #expect(stats.add(point(2, lat: 0.001, accuracy: 120)) == false)
        #expect(stats.distance == 0)
    }

    @Test func rejectsOutOfOrderAndTeleportingSamples() {
        var stats = RideStats()
        stats.add(point(10, lat: 0))
        #expect(stats.add(point(5, lat: 0.0001)) == false)
        // ~1.1 km in 1 s is a GPS jump, not a bike.
        #expect(stats.add(point(11, lat: 0.01)) == false)
        #expect(stats.distance == 0)
    }

    @Test func reanchorsAfterARealJump() {
        var stats = RideStats()
        stats.add(point(0, lat: 0))
        // Stale first fix, then the true position ~60 km away, confirmed by a second fix.
        #expect(stats.add(point(1, lat: 0.54)) == false)
        #expect(stats.add(point(2, lat: 0.5401)) == true)
        #expect(stats.add(point(3, lat: 0.5402)) == true)
        #expect(abs(stats.distance - 22.24) < 0.1)
    }

    @Test func singleSpikeIsStillRejected() {
        var stats = RideStats()
        stats.add(point(0, lat: 0))
        #expect(stats.add(point(1, lat: 0.54)) == false)
        // Back on the real track: the spike candidate is ignored.
        #expect(stats.add(point(2, lat: 0.0001)) == true)
        #expect(abs(stats.distance - 11.12) < 0.1)
    }

    @Test func usesReportedSpeedAndTracksMax() {
        var stats = RideStats()
        stats.add(point(0, lat: 0, speed: 4))
        stats.add(point(2, lat: 0.0001, speed: 8))
        stats.add(point(4, lat: 0.0002, speed: 6))
        #expect(stats.currentSpeed == 6)
        #expect(stats.maxSpeed == 8)
    }

    @Test func fallsBackToDerivedSpeedWhenInvalid() {
        var stats = RideStats()
        stats.add(point(0, lat: 0))
        stats.add(point(2, lat: 0.0001, speed: -1))
        #expect(abs(stats.currentSpeed - 5.56) < 0.05)
    }

    @Test func climbIgnoresJitterButCountsRealClimbs() {
        var stats = RideStats()
        // Jitter of ±2 m should not count.
        for (i, alt) in [100.0, 102, 100, 102, 100].enumerated() {
            stats.add(point(Double(i) * 2, lat: Double(i) * 0.00001, alt: alt))
        }
        #expect(stats.elevationGain == 0)
        // A real 10 m climb should.
        stats.add(point(12, lat: 0.0001, alt: 105))
        stats.add(point(14, lat: 0.00011, alt: 110))
        #expect(stats.elevationGain == 10)
    }

    @Test func buildsRideWithAverageSpeed() {
        var stats = RideStats()
        stats.add(point(0, lat: 0))
        stats.add(point(10, lat: 0.0005))
        let ride = stats.ride(startTime: start, endTime: start.addingTimeInterval(20))
        #expect(ride.totalDistance == stats.distance)
        #expect(abs(ride.averageSpeed - stats.distance / 20) < 0.0001)
        #expect(ride.locations.count == 2)
    }
}
