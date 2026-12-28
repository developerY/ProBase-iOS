import ActivityKit
import SwiftUI
import WidgetKit
import CoreUtil

/// Lock Screen and Dynamic Island presentation of a ride in progress.
/// The widget extension target only lists this in its `WidgetBundle`.
public struct RideLiveActivityWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        ActivityConfiguration(for: RideActivityAttributes.self) { context in
            LockScreenView(attributes: context.attributes, state: context.state)
                .activityBackgroundTint(Color.black.opacity(0.6))
                .activitySystemActionForegroundColor(.green)
        } dynamicIsland: { context in
            let attributes = context.attributes
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label {
                        Text(Formatters.speed(metersPerSecond: state.speed, units: attributes.units))
                    } icon: {
                        Image(systemName: "speedometer")
                    }
                    .font(.headline)
                    .monospacedDigit()
                }
                DynamicIslandExpandedRegion(.trailing) {
                    ElapsedText(attributes: attributes, state: state)
                        .font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Label(Formatters.distance(meters: state.distance, units: attributes.units),
                              systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                        Spacer()
                        Label(Formatters.elevation(meters: state.elevationGain, units: attributes.units),
                              systemImage: "mountain.2")
                    }
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                }
            } compactLeading: {
                Image(systemName: "bicycle")
                    .foregroundStyle(.green)
            } compactTrailing: {
                Text(Formatters.distance(meters: state.distance, units: attributes.units))
                    .monospacedDigit()
                    .frame(maxWidth: 64)
            } minimal: {
                Image(systemName: "bicycle")
                    .foregroundStyle(.green)
            }
            .keylineTint(.green)
        }
    }
}

private struct LockScreenView: View {
    let attributes: RideActivityAttributes
    let state: RideActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(state.isFinished ? "Ride Finished" : "Riding", systemImage: "bicycle")
                    .font(.headline)
                    .foregroundStyle(.green)
                Spacer()
                ElapsedText(attributes: attributes, state: state)
                    .font(.headline)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(Formatters.distance(meters: state.distance, units: attributes.units))
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                Spacer()
                VStack(alignment: .trailing) {
                    Text(Formatters.speed(metersPerSecond: state.speed, units: attributes.units))
                    Text("↑ \(Formatters.elevation(meters: state.elevationGain, units: attributes.units))")
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)
            }
            .monospacedDigit()
        }
        .padding()
    }
}

/// Elapsed time. While riding the system counts it up, so no updates are needed each second.
private struct ElapsedText: View {
    let attributes: RideActivityAttributes
    let state: RideActivityAttributes.ContentState

    var body: some View {
        Group {
            if state.isFinished {
                Image(systemName: "checkmark.circle.fill")
            } else {
                Text(attributes.startDate, style: .timer)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
    }
}

#Preview("Lock Screen", as: .content, using: RideActivityAttributes(startDate: .now.addingTimeInterval(-1_500), units: .metric)) {
    RideLiveActivityWidget()
} contentStates: {
    RideActivityAttributes.ContentState(distance: 8_420, speed: 6.4, elevationGain: 74)
    RideActivityAttributes.ContentState(distance: 21_400, speed: 0, elevationGain: 180, isFinished: true)
}
