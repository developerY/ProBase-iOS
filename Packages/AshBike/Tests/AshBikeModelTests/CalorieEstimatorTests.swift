import Foundation
import Testing
@testable import AshBikeModel

@Suite("CalorieEstimator")
struct CalorieEstimatorTests {
    @Test(arguments: [
        (3.0, 4.0),    // 10.8 km/h
        (5.0, 6.8),    // 18 km/h
        (6.0, 8.0),    // 21.6 km/h
        (6.5, 10.0),   // 23.4 km/h
        (8.0, 12.0),   // 28.8 km/h
        (10.0, 15.8),  // 36 km/h
    ])
    func metRisesWithSpeed(speed: Double, met: Double) {
        #expect(CalorieEstimator.met(forAverageSpeed: speed) == met)
    }

    @Test func oneHourModerateRideForSeventyKilograms() {
        // 8.0 MET × 70 kg × 1 h
        #expect(CalorieEstimator.kilocalories(averageSpeed: 6, duration: 3_600, weightKg: 70) == 560)
    }

    @Test func missingWeightUsesDefault() {
        let estimate = CalorieEstimator.kilocalories(averageSpeed: 6, duration: 3_600, weightKg: nil)
        #expect(estimate == 8 * CalorieEstimator.defaultWeightKg)
    }

    @Test func standingStillBurnsNothing() {
        #expect(CalorieEstimator.kilocalories(averageSpeed: 0, duration: 600, weightKg: 70) == 0)
        #expect(CalorieEstimator.kilocalories(averageSpeed: 6, duration: 0, weightKg: 70) == 0)
    }
}
