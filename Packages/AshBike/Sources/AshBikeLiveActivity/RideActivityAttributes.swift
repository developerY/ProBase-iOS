import ActivityKit
import Foundation
import CoreUtil

/// Live Activity data for a ride in progress.
/// Shared by the app (which starts and updates it) and the widget extension (which draws it).
public struct RideActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        /// Meters.
        public var distance: Double
        /// Meters per second.
        public var speed: Double
        /// Meters.
        public var elevationGain: Double
        /// `true` once the ride is stopped and the activity shows final totals.
        public var isFinished: Bool

        public init(distance: Double, speed: Double, elevationGain: Double, isFinished: Bool = false) {
            self.distance = distance
            self.speed = speed
            self.elevationGain = elevationGain
            self.isFinished = isFinished
        }
    }

    /// Drives the system-rendered timer, so the extension never needs per-second updates.
    public var startDate: Date
    public var units: UnitSystem

    public init(startDate: Date, units: UnitSystem) {
        self.startDate = startDate
        self.units = units
    }
}
