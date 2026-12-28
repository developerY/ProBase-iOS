import ActivityKit
import Foundation
import AshBikeLiveActivity
import CoreUtil

/// Starts, updates and ends the ride's Live Activity.
@MainActor
final class RideLiveActivityController {
    /// ActivityKit has an update budget, so only push new numbers this often.
    /// The elapsed-time display updates itself, so it isn't affected.
    private static let minimumUpdateInterval: TimeInterval = 5

    /// The running activity's ID. `Activity` isn't `Sendable`, so the controller keeps only its ID
    /// and the nonisolated helpers below look the activity up where they use it.
    private var activityID: String?
    private var lastUpdate: Date = .distantPast

    /// Ends Live Activities left over from an earlier launch, for example after a crash.
    nonisolated func endStaleActivities() async {
        for activity in Activity<RideActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    func start(startDate: Date, units: UnitSystem) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        do {
            let activity = try Activity.request(
                attributes: RideActivityAttributes(startDate: startDate, units: units),
                content: ActivityContent(
                    state: .init(distance: 0, speed: 0, elevationGain: 0),
                    staleDate: nil
                )
            )
            activityID = activity.id
        } catch {
            // Live Activities are a nice-to-have; the ride keeps recording without one.
            activityID = nil
        }
    }

    func update(_ state: RideActivityAttributes.ContentState, now: Date = .now) async {
        guard let activityID, now.timeIntervalSince(lastUpdate) >= Self.minimumUpdateInterval else { return }
        lastUpdate = now
        await Self.update(id: activityID, state: state)
    }

    /// Shows the final totals, then lets the system remove the activity after a while.
    func end(_ finalState: RideActivityAttributes.ContentState) async {
        guard let activityID else { return }
        var state = finalState
        state.isFinished = true
        self.activityID = nil
        lastUpdate = .distantPast
        await Self.end(id: activityID, state: state)
    }

    private nonisolated static func update(id: String, state: RideActivityAttributes.ContentState) async {
        guard let activity = Activity<RideActivityAttributes>.activities.first(where: { $0.id == id }) else { return }
        await activity.update(ActivityContent(state: state, staleDate: nil))
    }

    private nonisolated static func end(id: String, state: RideActivityAttributes.ContentState) async {
        guard let activity = Activity<RideActivityAttributes>.activities.first(where: { $0.id == id }) else { return }
        await activity.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: .default)
    }
}
