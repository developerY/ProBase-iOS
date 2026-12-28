import CoreLocation
import Foundation
import HealthKit

/// Records a ride as an outdoor cycling workout in Apple Health, with its GPS route.
///
/// HealthKit is optional: if it's unavailable or the person declines access, the ride is
/// still tracked and saved in the app. Callers treat every error here as non-fatal.
@MainActor
final class WorkoutRecorder {
    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var routeBuilder: HKWorkoutRouteBuilder?

    var isRecording: Bool { session != nil }

    /// Asks for Health access (first time only), then starts the workout session.
    func start(at date: Date) async throws {
        guard HKHealthStore.isHealthDataAvailable() else { return }

        let distance = HKQuantityType(.distanceCycling)
        let energy = HKQuantityType(.activeEnergyBurned)
        try await store.requestAuthorization(
            toShare: [HKWorkoutType.workoutType(), HKSeriesType.workoutRoute(), distance, energy],
            read: [energy, HKQuantityType(.heartRate)]
        )

        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .cycling
        configuration.locationType = .outdoor

        let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
        let builder = session.associatedWorkoutBuilder()
        let dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
        // The app measures distance from its own filtered GPS track and adds one sample when the
        // ride ends, so stop the data source collecting it too and counting the distance twice.
        dataSource.disableCollection(for: distance)
        builder.dataSource = dataSource

        session.startActivity(with: date)
        try await builder.beginCollection(at: date)

        self.session = session
        self.builder = builder
        routeBuilder = builder.seriesBuilder(for: .workoutRoute()) as? HKWorkoutRouteBuilder
    }

    /// Adds GPS samples to the workout route.
    func addRoute(_ locations: [CLLocation]) async throws {
        guard let routeBuilder, !locations.isEmpty else { return }
        try await routeBuilder.insertRouteData(locations)
    }

    /// Ends the session and saves the workout and route.
    /// - Parameter estimatedCalories: AshBike's own estimate. It's saved only if HealthKit measured
    ///   no active energy (for example no Apple Watch), so the ride still counts toward the Move ring.
    /// - Returns: The workout's active energy in kilocalories, measured or estimated.
    func finish(at date: Date, start: Date, distance: Double, routePointCount: Int,
                estimatedCalories: Double) async throws -> Double? {
        guard let session, let builder else { return nil }
        defer { reset() }

        session.stopActivity(with: date)
        session.end()

        if distance > 0 {
            let sample = HKQuantitySample(
                type: HKQuantityType(.distanceCycling),
                quantity: HKQuantity(unit: .meter(), doubleValue: distance),
                start: start,
                end: date
            )
            try await builder.addSamples([sample])
        }

        let energy = HKQuantityType(.activeEnergyBurned)
        let measured = builder.statistics(for: energy)?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
        if measured <= 0, estimatedCalories > 0 {
            let sample = HKQuantitySample(
                type: energy,
                quantity: HKQuantity(unit: .kilocalorie(), doubleValue: estimatedCalories),
                start: start,
                end: date
            )
            try await builder.addSamples([sample])
        }
        try await builder.endCollection(at: date)
        guard let workout = try await builder.finishWorkout() else { return nil }

        // The workout is saved at this point. A route needs at least two points, and a route
        // failure only loses the map in Health, so it isn't treated as a failed save.
        if routePointCount >= 2, let routeBuilder {
            _ = try? await routeBuilder.finishRoute(with: workout, metadata: nil)
        }

        return workout.statistics(for: HKQuantityType(.activeEnergyBurned))?
            .sumQuantity()?
            .doubleValue(for: .kilocalorie())
    }

    /// Ends the session without saving anything to Health.
    func discard() {
        session?.end()
        builder?.discardWorkout()
        reset()
    }

    private func reset() {
        session = nil
        builder = nil
        routeBuilder = nil
    }
}
