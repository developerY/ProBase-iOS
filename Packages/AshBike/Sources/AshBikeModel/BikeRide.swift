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
                elevationGain: 180, caloriesBurned: 540, notes: "Lakeside loop",
                locations: sampleRoute(start: now.addingTimeInterval(-86_400 - 3_600), latitude: 37.3349, longitude: -122.0090, loop: true)
            ),
            BikeRide(
                startTime: now.addingTimeInterval(-3 * 86_400 - 1_800),
                endTime: now.addingTimeInterval(-3 * 86_400),
                totalDistance: 9_800, averageSpeed: 5.4, maxSpeed: 9.1,
                elevationGain: 60, caloriesBurned: 240,
                locations: sampleRoute(start: now.addingTimeInterval(-3 * 86_400 - 1_800), latitude: 37.3230, longitude: -122.0320, loop: false)
            ),
            BikeRide(
                startTime: now.addingTimeInterval(-5 * 86_400 - 2_700),
                endTime: now.addingTimeInterval(-5 * 86_400),
                totalDistance: 15_600, averageSpeed: 5.8, maxSpeed: 10.4,
                elevationGain: 240, caloriesBurned: 410, notes: "Hill repeats",
                locations: sampleRoute(start: now.addingTimeInterval(-5 * 86_400 - 2_700), latitude: 37.3110, longitude: -122.0510, loop: true)
            ),
            BikeRide(
                startTime: now.addingTimeInterval(-8 * 86_400 - 1_500),
                endTime: now.addingTimeInterval(-8 * 86_400),
                totalDistance: 7_200, averageSpeed: 4.8, maxSpeed: 8.3,
                elevationGain: 35, caloriesBurned: 170, notes: "Coffee run",
                locations: sampleRoute(start: now.addingTimeInterval(-8 * 86_400 - 1_500), latitude: 37.3300, longitude: -122.0150, loop: false)
            ),
            BikeRide(
                startTime: now.addingTimeInterval(-12 * 86_400 - 5_400),
                endTime: now.addingTimeInterval(-12 * 86_400),
                totalDistance: 38_500, averageSpeed: 7.1, maxSpeed: 13.6,
                elevationGain: 410, caloriesBurned: 980, notes: "Weekend long ride",
                locations: sampleRoute(start: now.addingTimeInterval(-12 * 86_400 - 5_400), latitude: 37.3400, longitude: -122.0600, loop: true)
            ),
            BikeRide(
                startTime: now.addingTimeInterval(-35 * 86_400 - 2_400),
                endTime: now.addingTimeInterval(-35 * 86_400),
                totalDistance: 18_200, averageSpeed: 6.3, maxSpeed: 11.0,
                elevationGain: 150, caloriesBurned: 450, notes: "Bay trail",
                locations: sampleRoute(start: now.addingTimeInterval(-35 * 86_400 - 2_400), latitude: 37.4100, longitude: -122.0300, loop: false)
            ),
        ]
    }()

    /// A wavy or looping GPS track for sample rides.
    private static func sampleRoute(start: Date, latitude: Double, longitude: Double, loop: Bool) -> [LocationPoint] {
        (0..<60).map { i in
            let t = Double(i) / 59
            let lat: Double
            let lon: Double
            if loop {
                lat = latitude + sin(t * 2 * .pi) * 0.008
                lon = longitude + (1 - cos(t * 2 * .pi)) * 0.006
            } else {
                lat = latitude + t * 0.02
                lon = longitude + sin(t * 6) * 0.003
            }
            return LocationPoint(latitude: lat, longitude: lon, altitude: 30 + sin(t * 4) * 15,
                                 timestamp: start.addingTimeInterval(t * 1_800), speed: 5 + sin(t * 9) * 1.5)
        }
    }
}
