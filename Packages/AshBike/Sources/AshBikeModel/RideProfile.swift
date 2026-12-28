import Foundation

/// A point on a ride's elevation and speed profile, plotted against distance.
public struct RideProfileSample: Hashable, Sendable, Identifiable {
    /// Meters from the start.
    public var distance: Double
    /// Meters, if the GPS reported altitude.
    public var altitude: Double?
    /// Meters per second, if known.
    public var speed: Double?

    public var id: Double { distance }

    public init(distance: Double, altitude: Double?, speed: Double?) {
        self.distance = distance
        self.altitude = altitude
        self.speed = speed
    }
}

extension BikeRide {
    /// Elevation and speed against distance, thinned to at most `maxSamples` points so long
    /// rides stay cheap to chart.
    public func profile(maxSamples: Int = 300) -> [RideProfileSample] {
        guard !locations.isEmpty, maxSamples > 1 else { return [] }

        var samples: [RideProfileSample] = []
        samples.reserveCapacity(locations.count)
        var distance = 0.0
        for (index, point) in locations.enumerated() {
            if index > 0 {
                distance += RideStats.distance(from: locations[index - 1], to: point)
            }
            samples.append(RideProfileSample(distance: distance, altitude: point.altitude, speed: point.speed))
        }

        guard samples.count > maxSamples else { return samples }
        // Keep evenly spaced samples, always including the last one so the chart reaches the finish.
        let stride = Double(samples.count - 1) / Double(maxSamples - 1)
        return (0..<maxSamples).map { samples[Int((Double($0) * stride).rounded())] }
    }
}
