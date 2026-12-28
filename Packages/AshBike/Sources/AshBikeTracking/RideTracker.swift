import CoreLocation
import Foundation
import Observation
import AshBikeData
import AshBikeLiveActivity
import AshBikeModel
import CoreUtil

/// Records a ride: GPS track and live stats, an Apple Health cycling workout, and a Live Activity.
/// When the ride stops, it's saved to `RideRepository`.
///
/// One instance per app, injected with `.environment`.
@MainActor
@Observable
public final class RideTracker {
    public enum Phase: Equatable, Sendable {
        case idle
        case starting
        case recording
        case stopping
    }

    /// Problems the UI should explain to the rider.
    public enum Issue: Equatable, Sendable {
        case locationDenied
        case locationUnavailable
        case healthUnavailable(String)
        case saveFailed(String)
    }

    public private(set) var phase: Phase = .idle
    public private(set) var stats = RideStats()
    public private(set) var startDate: Date?
    public private(set) var issue: Issue?
    /// The most recently saved ride, so the UI can offer a summary.
    public private(set) var lastSavedRide: BikeRide?

    public var isRecording: Bool { phase == .recording }

    private let repository: RideRepository
    private let workout = WorkoutRecorder()
    private let liveActivity = RideLiveActivityController()

    private var updatesTask: Task<Void, Never>?
    /// Holds when-in-use authorization for the ride and triggers the permission prompt.
    private var serviceSession: CLServiceSession?
    /// Keeps location updates flowing while the app is in the background.
    private var backgroundSession: CLBackgroundActivitySession?
    /// GPS samples not yet sent to the HealthKit route builder; sent in batches.
    private var pendingRoute: [CLLocation] = []
    private var routePointCount = 0

    public init(repository: RideRepository) {
        self.repository = repository
        Task { await liveActivity.endStaleActivities() }
    }

    /// Elapsed ride time at `now`.
    public func elapsed(at now: Date = .now) -> Duration {
        guard let startDate else { return .zero }
        return .seconds(max(0, now.timeIntervalSince(startDate)))
    }

    public func start(units: UnitSystem) async {
        guard phase == .idle else { return }
        phase = .starting
        issue = nil
        stats = RideStats()
        pendingRoute = []
        routePointCount = 0

        let start = Date.now
        startDate = start

        serviceSession = CLServiceSession(authorization: .whenInUse)
        backgroundSession = CLBackgroundActivitySession()

        do {
            try await workout.start(at: start)
        } catch {
            issue = .healthUnavailable(error.localizedDescription)
        }

        liveActivity.start(startDate: start, units: units)
        phase = .recording
        updatesTask = Task { [weak self] in await self?.receiveLocationUpdates() }
    }

    public func stop() async {
        guard phase == .recording else { return }
        phase = .stopping
        let end = Date.now

        updatesTask?.cancel()
        updatesTask = nil
        backgroundSession?.invalidate()
        backgroundSession = nil
        serviceSession?.invalidate()
        serviceSession = nil

        let start = startDate ?? end
        await flushRoute()

        var calories: Double?
        do {
            calories = try await workout.finish(at: end, start: start, distance: stats.distance, routePointCount: routePointCount)
        } catch {
            issue = .healthUnavailable(error.localizedDescription)
        }

        let ride = stats.ride(startTime: start, endTime: end, caloriesBurned: Int((calories ?? 0).rounded()))
        repository.save(ride)
        if let error = repository.lastError {
            issue = .saveFailed(error)
        }
        lastSavedRide = ride

        await liveActivity.end(liveState)
        stats = RideStats()
        startDate = nil
        phase = .idle
    }

    /// Stops recording without saving the ride anywhere.
    public func discard() async {
        guard phase == .recording else { return }
        updatesTask?.cancel()
        updatesTask = nil
        backgroundSession?.invalidate()
        backgroundSession = nil
        serviceSession?.invalidate()
        serviceSession = nil
        workout.discard()
        await liveActivity.end(liveState)
        stats = RideStats()
        startDate = nil
        phase = .idle
    }

    public func clearIssue() {
        issue = nil
    }

    // MARK: - Location

    private func receiveLocationUpdates() async {
        do {
            for try await update in CLLocationUpdate.liveUpdates(.fitness) {
                if Task.isCancelled { break }

                if update.authorizationDenied || update.authorizationDeniedGlobally {
                    issue = .locationDenied
                    continue
                }
                if update.locationUnavailable {
                    issue = .locationUnavailable
                    continue
                }
                guard let location = update.location else { continue }
                if issue == .locationUnavailable || issue == .locationDenied {
                    issue = nil
                }
                await handle(location)
            }
        } catch {
            issue = .locationUnavailable
        }
    }

    private func handle(_ location: CLLocation) async {
        guard phase == .recording else { return }
        // Core Location can deliver a cached fix from before the ride; it isn't part of this ride.
        if let startDate, location.timestamp < startDate.addingTimeInterval(-5) { return }
        let point = LocationPoint(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            altitude: location.verticalAccuracy >= 0 ? location.altitude : nil,
            timestamp: location.timestamp,
            speed: location.speed >= 0 ? location.speed : nil,
            course: location.course >= 0 ? location.course : nil,
            accuracy: location.horizontalAccuracy
        )
        guard stats.add(point) else { return }

        pendingRoute.append(location)
        if pendingRoute.count >= 10 {
            await flushRoute()
        }
        await liveActivity.update(liveState)
    }

    private func flushRoute() async {
        guard workout.isRecording, !pendingRoute.isEmpty else { return }
        let batch = pendingRoute
        pendingRoute = []
        do {
            try await workout.addRoute(batch)
            routePointCount += batch.count
        } catch {
            // A lost batch only leaves a gap in the Health route; the app keeps its own copy.
        }
    }

    private var liveState: RideActivityAttributes.ContentState {
        .init(distance: stats.distance, speed: stats.currentSpeed, elevationGain: stats.elevationGain)
    }
}
