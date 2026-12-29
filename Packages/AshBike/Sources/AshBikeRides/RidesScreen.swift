import SwiftUI
import AshBikeModel
import AshBikeData
import AshBikeUI
import CoreUI
import CoreUtil

/// Ride history, grouped by month, with a route thumbnail on each ride.
public struct RidesScreen: View {
    @Environment(RideRepository.self) private var repository
    @AppStorage(AppSettingsKeys.units) private var units: UnitSystem = .metric

    public init() {}

    public var body: some View {
        Group {
            if repository.rides.isEmpty {
                ContentUnavailableView(
                    "No Rides Yet",
                    systemImage: "bicycle",
                    description: Text("Rides you record appear here.")
                )
            } else {
                List {
                    ForEach(RideMonth.group(repository.rides)) { month in
                        Section {
                            ForEach(month.rides) { ride in
                                NavigationLink(value: ride) {
                                    RideCard(ride: ride, units: units)
                                }
                            }
                            .onDelete { offsets in
                                offsets.map { month.rides[$0] }.forEach(repository.delete)
                            }
                        } header: {
                            MonthHeader(month: month, units: units)
                        }
                        .headerProminence(.increased)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Rides")
        .navigationDestination(for: BikeRide.self) { ride in
            RideDetailScreen(ride: ride)
        }
    }
}

/// "December 2026" with the month's ride count, distance and time.
private struct MonthHeader: View {
    let month: RideMonth
    let units: UnitSystem

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(month.start, format: .dateTime.month(.wide).year())
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)
            // Automatic grammar agreement: "1 ride", "3 rides".
            Text("^[\(month.rides.count) ride](inflect: true) · \(Formatters.distance(meters: month.totalDistance, units: units)) · \(Formatters.duration(month.totalDuration))")
                .font(.subheadline)
                // Color.secondary, not .secondary: inside a section header, which is already secondary,
                // the hierarchical style would resolve one level lighter and lose contrast.
                .foregroundStyle(Color.secondary)
                .monospacedDigit()
        }
        .textCase(nil)
        .accessibilityElement(children: .combine)
    }
}

/// One ride: route thumbnail, title, date and key stats.
private struct RideCard: View {
    let ride: BikeRide
    let units: UnitSystem

    var body: some View {
        HStack(spacing: 14) {
            RouteThumbnail(ride: ride)
                .frame(width: 76, height: 76)
                .clipShape(.rect(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 4) {
                Text(ride.notes ?? ride.startTime.formatted(.dateTime.weekday(.wide).hour().minute()))
                    .font(.headline)
                    .lineLimit(1)
                Text(ride.startTime, format: .dateTime.month(.abbreviated).day().hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Label(Formatters.distance(meters: ride.totalDistance, units: units),
                          systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    Label(Formatters.duration(ride.duration), systemImage: "timer")
                    Label(Formatters.speed(metersPerSecond: ride.averageSpeed, units: units),
                          systemImage: "speedometer")
                }
                .font(.caption)
                .labelStyle(CompactLabelStyle())
                .monospacedDigit()
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// Icon and text with tight spacing, so three stats fit on one line.
private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon.foregroundStyle(.secondary)
            configuration.title
        }
    }
}

#Preview {
    NavigationStack { RidesScreen() }
        .environment(RideRepository.preview())
}
