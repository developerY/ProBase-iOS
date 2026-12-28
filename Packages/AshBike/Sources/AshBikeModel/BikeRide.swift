import Foundation

/// A completed ride.
public struct BikeRide: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var startTime: Date
    public var endTime: Date
    /// Meters.
    public var totalDistance: Double
    /// Meters per second.
    public var averageSpeed: Double
    /// Meters per second.
    public var maxSpeed: Double
    /// Meters.
    public var elevationGain: Double
    public var caloriesBurned: Int
    public var notes: String?
    public var locations: [LocationPoint]

    public init(
        id: UUID = UUID(),
        startTime: Date,
        endTime: Date,
        totalDistance: Double,
        averageSpeed: Double,
        maxSpeed: Double,
        elevationGain: Double = 0,
        caloriesBurned: Int = 0,
        notes: String? = nil,
        locations: [LocationPoint] = []
    ) {
        self.id = id
        self.startTime = startTime
        self.endTime = endTime
        self.totalDistance = totalDistance
        self.averageSpeed = averageSpeed
        self.maxSpeed = maxSpeed
        self.elevationGain = elevationGain
        self.caloriesBurned = caloriesBurned
        self.notes = notes
        self.locations = locations
    }

    public var duration: Duration {
        .seconds(max(0, endTime.timeIntervalSince(startTime)))
    }
}

/// One GPS sample.
public struct LocationPoint: Hashable, Codable, Sendable {
    public var latitude: Double
    public var longitude: Double
    public var altitude: Double?
    public var timestamp: Date
    /// Meters per second.
    public var speed: Double?
    public var course: Double?
    /// Horizontal accuracy in meters.
    public var accuracy: Double?

    public init(
        latitude: Double,
        longitude: Double,
        altitude: Double? = nil,
        timestamp: Date,
        speed: Double? = nil,
        course: Double? = nil,
        accuracy: Double? = nil
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
        self.timestamp = timestamp
        self.speed = speed
        self.course = course
        self.accuracy = accuracy
    }
}

extension BikeRide {
    /// Sample data for previews and tests.
    public static let samples: [BikeRide] = {
        let now = Date.now
        return [
            BikeRide(
                startTime: now.addingTimeInterval(-86_400 - 3_600),
                endTime: now.addingTimeInterval(-86_400),
                totalDistance: 21_400, averageSpeed: 5.9, maxSpeed: 11.2,
                elevationGain: 180, caloriesBurned: 540, notes: "Lakeside loop"
            ),
            BikeRide(
                startTime: now.addingTimeInterval(-3 * 86_400 - 1_800),
                endTime: now.addingTimeInterval(-3 * 86_400),
                totalDistance: 9_800, averageSpeed: 5.4, maxSpeed: 9.1,
                elevationGain: 60, caloriesBurned: 240
            ),
        ]
    }()
}
