import Foundation
import SwiftData
import AshBikeModel

/// SwiftData entity for a ride.
/// Kept internal to this module; other modules only see `BikeRide`.
@Model
final class RideRecord {
    @Attribute(.unique) var id: UUID
    var startTime: Date
    var endTime: Date
    var totalDistance: Double
    var averageSpeed: Double
    var maxSpeed: Double
    var elevationGain: Double
    var caloriesBurned: Int
    var notes: String?
    /// GPS track stored as encoded data so large tracks don't become thousands of rows.
    @Attribute(.externalStorage) var locationsData: Data?

    init(_ ride: BikeRide) {
        id = ride.id
        startTime = ride.startTime
        endTime = ride.endTime
        totalDistance = ride.totalDistance
        averageSpeed = ride.averageSpeed
        maxSpeed = ride.maxSpeed
        elevationGain = ride.elevationGain
        caloriesBurned = ride.caloriesBurned
        notes = ride.notes
        locationsData = try? JSONEncoder().encode(ride.locations)
    }

    var ride: BikeRide {
        BikeRide(
            id: id,
            startTime: startTime,
            endTime: endTime,
            totalDistance: totalDistance,
            averageSpeed: averageSpeed,
            maxSpeed: maxSpeed,
            elevationGain: elevationGain,
            caloriesBurned: caloriesBurned,
            notes: notes,
            locations: locationsData.flatMap { try? JSONDecoder().decode([LocationPoint].self, from: $0) } ?? []
        )
    }
}
