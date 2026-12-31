import MapKit
import SwiftUI
import AshBikeModel
import AshBikeTracking
import AshBikeUI
import CoreUtil

/// Ride dashboard. The live route map fills the screen. The speed gauge, stats and controls
/// float above it on Liquid Glass.
public struct HomeScreen: View {
    @Environment(RideTracker.self) private var tracker
    @AppStorage(AppSettingsKeys.units) private var units: UnitSystem = .metric
    @State private var confirmingStop = false
    @Namespace private var mapScope

    public init() {}

    public var body: some View {
        ZStack {
            RideMapView(points: tracker.stats.points, mode: .live, scope: mapScope)
                .ignoresSafeArea()

            VStack {
                gauge
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .topTrailing) { mapButtons }
                Spacer()
                controls
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
        .mapScope(mapScope)
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("End this ride?", isPresented: $confirmingStop, titleVisibility: .visible) {
            Button("Save Ride") { Task { await tracker.stop() } }
            Button("Discard Ride", role: .destructive) { Task { await tracker.discard() } }
            Button("Keep Riding", role: .cancel) { tracker.cancelStopping() }
        }
    }

    private var gauge: some View {
        SpeedGauge(
            speed: tracker.isRecording ? tracker.stats.currentSpeed : nil,
            heading: tracker.stats.points.last?.course,
            units: units
        )
        .padding(14)
        .glassEffect(.regular, in: .circle)
        .frame(maxWidth: 240)
        .padding(.top, 8)
    }

    /// Map controls, placed inside the safe area beside the gauge.
    private var mapButtons: some View {
        VStack(spacing: 10) {
            MapUserLocationButton(scope: mapScope)
            MapCompass(scope: mapScope)
        }
        .buttonBorderShape(.circle)
        .padding(.top, 8)
    }

    /// Glass panels that blend together: issue banner, live stats, and the start/stop button.
    private var controls: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(spacing: 12) {
                if let issue = tracker.issue {
                    IssueBanner(issue: issue) { tracker.clearIssue() }
                        .padding()
                        .glassEffect(.regular.tint(.orange.opacity(0.25)), in: .rect(cornerRadius: 24))
                        .transition(.opacity)
                }
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    statsRow(now: context.date)
                }
                .padding(.vertical, 14)
                .padding(.horizontal, 8)
                .glassEffect(.regular, in: .rect(cornerRadius: 28))

                startStopButton
            }
        }
        .animation(.smooth, value: tracker.issue)
    }

    private func statsRow(now: Date) -> some View {
        let stats = tracker.stats
        let elapsed = tracker.elapsed(at: now)
        let average = stats.averageSpeed(over: Double(elapsed.components.seconds))
        return HStack(spacing: 0) {
            LiveStat("Time", value: Formatters.duration(elapsed))
            Divider().frame(height: 32)
            LiveStat("Distance", value: Formatters.distance(meters: stats.distance, units: units))
            Divider().frame(height: 32)
            LiveStat("Avg", value: Formatters.speed(metersPerSecond: average, units: units))
            Divider().frame(height: 32)
            LiveStat("Climb", value: Formatters.elevation(meters: stats.elevationGain, units: units))
        }
    }

    @ViewBuilder
    private var startStopButton: some View {
        let recording = tracker.isRecording
        let busy = tracker.phase == .starting || tracker.phase == .stopping
        Button {
            if recording {
                tracker.beginStopping()
                confirmingStop = true
            } else {
                Task { await tracker.start(units: units) }
            }
        } label: {
            Label(recording ? "Stop Ride" : "Start Ride",
                  systemImage: recording ? "stop.fill" : "play.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
        .tint(recording ? .red : .green)
        .disabled(busy)
    }
}

/// One compact value in the live stats panel.
private struct LiveStat: View {
    let title: LocalizedStringKey
    let value: String

    init(_ title: LocalizedStringKey, value: String) {
        self.title = title
        self.value = value
    }

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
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
            "The ride couldn't be saved. Check that your device has free storage."
        case .savedTemporarily:
            "This ride won't be kept after you close AshBike, because your saved rides couldn't be opened. Close AshBike and open it again."
        }
    }
}

#Preview {
    NavigationStack { HomeScreen() }
        .environment(RideTracker(repository: .preview()))
}
