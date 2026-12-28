import SwiftUI
import AshBikeModel
import CoreUI
import CoreUtil

/// Ride dashboard. GPS speed/distance tracking comes next; this version tracks elapsed ride time.
public struct HomeScreen: View {
    @AppStorage(AppSettingsKeys.units) private var units: UnitSystem = .metric
    @State private var rideStart: Date?

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                speedometer
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    statsGrid(now: context.date)
                }
                startStopButton
            }
            .padding()
        }
        .navigationTitle("AshBike")
    }

    private var speedometer: some View {
        VStack(spacing: 4) {
            Text("—")
                .font(.system(size: 88, weight: .bold, design: .rounded))
            Text(units == .metric ? "km/h" : "mph")
                .font(.title3)
                .foregroundStyle(.secondary)
            Text("Live GPS speed is coming soon")
                .font(.footnote)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .background(.fill.quaternary, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }

    private func statsGrid(now: Date) -> some View {
        let elapsed: Duration = rideStart.map { .seconds(now.timeIntervalSince($0)) } ?? .zero
        return Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                StatTile("Duration", value: Formatters.duration(elapsed), systemImage: "timer")
                StatTile("Distance", value: Formatters.distance(meters: 0, units: units),
                         systemImage: "point.topleft.down.to.point.bottomright.curvepath")
            }
        }
    }

    private var startStopButton: some View {
        Button {
            rideStart = rideStart == nil ? .now : nil
        } label: {
            Label(rideStart == nil ? "Start Ride" : "Stop Ride",
                  systemImage: rideStart == nil ? "play.fill" : "stop.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
        .tint(rideStart == nil ? .green : .red)
    }
}

#Preview {
    NavigationStack { HomeScreen() }
}
