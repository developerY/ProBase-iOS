import Foundation

/// Running totals for a ride in progress, built from GPS samples.
///
/// Pure value type with no framework dependencies so the maths can be unit tested.
/// Feed samples in time order with `add(_:)`; noisy samples are rejected.
public struct RideStats: Hashable, Sendable {
    /// Samples with a horizontal accuracy worse than this (meters) are ignored.
    public static let maxHorizontalAccuracy: Double = 50
    /// Altitude must rise this far (meters) above the last low point before it counts as climb.
    /// Filters out GPS altitude jitter, which would otherwise inflate elevation gain.
    public static let climbThreshold: Double = 3
    /// Implied speeds above this (m/s, ~108 km/h) are treated as GPS jumps and ignored.
    public static let maxPlausibleSpeed: Double = 30

    /// Meters.
    public private(set) var distance: Double = 0
    /// Meters per second, from the most recent accepted sample.
    public private(set) var currentSpeed: Double = 0
    /// Meters per second.
    public private(set) var maxSpeed: Double = 0
    /// Meters.
    public private(set) var elevationGain: Double = 0
    /// Accepted samples, in time order.
    public private(set) var points: [LocationPoint] = []

    /// Lowest altitude since the last counted climb.
    private var altitudeBaseline: Double?
    /// The most recent sample rejected as a jump. If the next sample agrees with it, the jump was
    /// real (for example a stale first fix, or GPS lost in a tunnel) and tracking re-anchors there,
    /// instead of rejecting every later sample against an outdated point.
    private var jumpCandidate: LocationPoint?

    public init() {}

    /// Adds a GPS sample. Returns `false` if the sample was rejected as noise.
    @discardableResult
    public mutating func add(_ point: LocationPoint) -> Bool {
        if let accuracy = point.accuracy, accuracy < 0 || accuracy > Self.maxHorizontalAccuracy {
            return false
        }

        if let last = points.last {
            let seconds = point.timestamp.timeIntervalSince(last.timestamp)
            guard seconds > 0 else { return false }

            let step = Self.distance(from: last, to: point)
            let derivedSpeed = step / seconds
            if derivedSpeed <= Self.maxPlausibleSpeed {
                distance += step
                currentSpeed = point.speed.flatMap { $0 >= 0 ? $0 : nil } ?? derivedSpeed
                jumpCandidate = nil
            } else if let candidate = jumpCandidate, Self.isPlausibleStep(from: candidate, to: point) {
                // Two samples agree on the new position: start a new segment from the candidate.
                // The jump itself isn't counted as distance.
                let candidateStep = Self.distance(from: candidate, to: point)
                distance += candidateStep
                currentSpeed = point.speed.flatMap { $0 >= 0 ? $0 : nil }
                    ?? candidateStep / point.timestamp.timeIntervalSince(candidate.timestamp)
                points.append(candidate)
                altitudeBaseline = candidate.altitude
                jumpCandidate = nil
            } else {
                jumpCandidate = point
                return false
            }
        } else {
            currentSpeed = point.speed.flatMap { $0 >= 0 ? $0 : nil } ?? 0
        }

        maxSpeed = max(maxSpeed, min(currentSpeed, Self.maxPlausibleSpeed))
        updateClimb(with: point.altitude)
        points.append(point)
        return true
    }

    /// Average speed over the elapsed time, in meters per second.
    public func averageSpeed(over elapsed: TimeInterval) -> Double {
        elapsed > 0 ? distance / elapsed : 0
    }

    /// Builds the finished ride.
    public func ride(startTime: Date, endTime: Date, caloriesBurned: Int = 0, notes: String? = nil) -> BikeRide {
        BikeRide(
            startTime: startTime,
            endTime: endTime,
            totalDistance: distance,
            averageSpeed: averageSpeed(over: endTime.timeIntervalSince(startTime)),
            maxSpeed: maxSpeed,
            elevationGain: elevationGain,
            caloriesBurned: caloriesBurned,
            notes: notes,
            locations: points
        )
    }

    private mutating func updateClimb(with altitude: Double?) {
        guard let altitude else { return }
        guard let baseline = altitudeBaseline else {
            altitudeBaseline = altitude
            return
        }
        if altitude < baseline {
            altitudeBaseline = altitude
        } else if altitude - baseline >= Self.climbThreshold {
            elevationGain += altitude - baseline
            altitudeBaseline = altitude
        }
    }

    private static func isPlausibleStep(from a: LocationPoint, to b: LocationPoint) -> Bool {
        let seconds = b.timestamp.timeIntervalSince(a.timestamp)
        return seconds > 0 && distance(from: a, to: b) / seconds <= maxPlausibleSpeed
    }

    /// Great-circle distance in meters (haversine).
    static func distance(from a: LocationPoint, to b: LocationPoint) -> Double {
        let earthRadius = 6_371_000.0
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let dLat = lat2 - lat1
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earthRadius * asin(min(1, sqrt(h)))
    }
}
