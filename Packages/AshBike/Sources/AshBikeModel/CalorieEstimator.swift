import Foundation

/// Estimates cycling energy from rider weight and average speed, for rides with no Apple Watch.
/// Apple Health usually records no active energy for an iPhone-only ride.
///
/// Uses MET values for road cycling from the Compendium of Physical Activities:
/// kcal = MET × body weight (kg) × hours.
public enum CalorieEstimator {
    /// Used when the rider hasn't entered a weight.
    public static let defaultWeightKg: Double = 75

    /// MET for an average speed in meters per second.
    public static func met(forAverageSpeed speed: Double) -> Double {
        let kmh = speed * 3.6
        switch kmh {
        case ..<1: return 0          // Not really moving.
        case ..<16: return 4.0       // Leisurely.
        case ..<19: return 6.8       // Light effort.
        case ..<22: return 8.0       // Moderate effort.
        case ..<25: return 10.0      // Vigorous effort.
        case ..<30: return 12.0      // Racing pace.
        default: return 15.8         // Very fast racing.
        }
    }

    /// Kilocalories for a ride.
    public static func kilocalories(averageSpeed: Double, duration: TimeInterval, weightKg: Double?) -> Double {
        guard duration > 0 else { return 0 }
        let weight = weightKg.flatMap { $0 > 0 ? $0 : nil } ?? defaultWeightKg
        return met(forAverageSpeed: averageSpeed) * weight * duration / 3_600
    }
}
