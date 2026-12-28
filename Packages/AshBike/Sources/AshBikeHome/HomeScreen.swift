import SwiftUI
import AshBikeModel
import AshBikeTracking
import CoreUI
import CoreUtil

/// Ride dashboard: live GPS speed, distance, climb and time, with start and stop.
public struct HomeScreen: View {
    @Environment(RideTracker.self) private var tracker
    @AppStorage(AppSettingsKeys.units) private var units: UnitSystem = .metric
    @State private var confirmingStop = false

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                speedometer
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    statsGrid(now: context.date)
                }
                if let issue = tracker.issue {
                    IssueBanner(issue: issue) { tracker.clearIssue() }
                }
                startStopButton
            }
            .padding()
        }
        .navigationTitle("AshBike")
        .confirmationDialog("End this ride?", isPresented: $confirmingStop, titleVisibility: .visible) {
            Button("Save Ride") { Task { await tracker.stop() } }
            Button("Discard Ride", role: .destructive) { Task { await tracker.discard() } }
        }
    }

    private var speedometer: some View {
        VStack(spacing: 4) {
            Text(tracker.isRecording ? speedNumber : "—")
                .font(.system(size: 88, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.default, value: speedNumber)
            Text(units == .metric ? "km/h" : "mph")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .background(.fill.quaternary, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }

    /// Current speed as a bare number in the chosen units, e.g. "24".
    private var speedNumber: String {
        let measurement = Measurement(value: tracker.stats.currentSpeed, unit: UnitSpeed.metersPerSecond)
            .converted(to: units == .metric ? .kilometersPerHour : .milesPerHour)
        return measurement.value.formatted(.number.precision(.fractionLength(0)))
    }

    private func statsGrid(now: Date) -> some View {
        let stats = tracker.stats
        let elapsed = tracker.elapsed(at: now)
        let average = stats.averageSpeed(over: Double(elapsed.components.seconds))
        return Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                StatTile("Duration", value: Formatters.duration(elapsed), systemImage: "timer")
                StatTile("Distance", value: Formatters.distance(meters: stats.distance, units: units),
                         systemImage: "point.topleft.down.to.point.bottomright.curvepath")
            }
            GridRow {
                StatTile("Avg Speed", value: Formatters.speed(metersPerSecond: average, units: units),
                         systemImage: "speedometer")
                StatTile("Climb", value: Formatters.elevation(meters: stats.elevationGain, units: units),
                         systemImage: "mountain.2")
            }
        }
    }

    @ViewBuilder
    private var startStopButton: some View {
        let recording = tracker.isRecording
        let busy = tracker.phase == .starting || tracker.phase == .stopping
        Button {
            if recording {
                confirmingStop = true
            } else {
                Task { await tracker.start(units: units) }
            }
        } label: {
            Label(recording ? "Stop Ride" : "Start Ride",
                  systemImage: recording ? "stop.fill" : "play.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
        .tint(recording ? .red : .green)
        .disabled(busy)
    }
}

/// Explains a tracking problem, with a link to Settings when the fix is there.
private struct IssueBanner: View {
    let issue: RideTracker.Issue
    let dismiss: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 6) {
                Text(message)
                    .font(.subheadline)
                if issue == .locationDenied {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .font(.subheadline.weight(.semibold))
                }
            }
            Spacer(minLength: 0)
            Button("Dismiss", systemImage: "xmark", action: dismiss)
                .labelStyle(.iconOnly)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(.fill.tertiary, in: .rect(cornerRadius: 16))
    }

    private var message: LocalizedStringKey {
        switch issue {
        case .locationDenied:
            "AshBike needs location access to measure speed and distance."
        case .locationUnavailable:
            "Waiting for GPS. Speed and distance will start when your location is found."
        case .healthUnavailable:
            "This ride won't be saved to Apple Health. It will still be saved in AshBike."
        case .saveFailed:
            "The ride couldn't be saved."
        }
    }
}

#Preview {
    NavigationStack { HomeScreen() }
        .environment(RideTracker(repository: .preview()))
}
