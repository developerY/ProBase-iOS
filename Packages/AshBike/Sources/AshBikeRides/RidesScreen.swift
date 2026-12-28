import SwiftUI
import AshBikeModel
import AshBikeData
import CoreUI
import CoreUtil

/// Ride history.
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
                    ForEach(repository.rides) { ride in
                        NavigationLink(value: ride) {
                            RideRow(ride: ride, units: units)
                        }
                    }
                    .onDelete { offsets in
                        offsets.map { repository.rides[$0] }.forEach(repository.delete)
                    }
                }
            }
        }
        .navigationTitle("Rides")
        .navigationDestination(for: BikeRide.self) { ride in
            RideDetailScreen(ride: ride)
        }
    }
}

private struct RideRow: View {
    let ride: BikeRide
    let units: UnitSystem

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(ride.notes ?? ride.startTime.formatted(date: .abbreviated, time: .shortened))
                .font(.headline)
            HStack {
                Text(Formatters.distance(meters: ride.totalDistance, units: units))
                Text("·")
                Text(Formatters.duration(ride.duration))
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
    }
}

/// Ride analytics. Map and elevation charts come later.
public struct RideDetailScreen: View {
    let ride: BikeRide
    @AppStorage(AppSettingsKeys.units) private var units: UnitSystem = .metric

    public init(ride: BikeRide) {
        self.ride = ride
    }

    public var body: some View {
        ScrollView {
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    StatTile("Distance", value: Formatters.distance(meters: ride.totalDistance, units: units),
                             systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    StatTile("Duration", value: Formatters.duration(ride.duration), systemImage: "timer")
                }
                GridRow {
                    StatTile("Avg Speed", value: Formatters.speed(metersPerSecond: ride.averageSpeed, units: units),
                             systemImage: "speedometer")
                    StatTile("Max Speed", value: Formatters.speed(metersPerSecond: ride.maxSpeed, units: units),
                             systemImage: "gauge.with.dots.needle.100percent")
                }
                GridRow {
                    StatTile("Climb", value: Formatters.elevation(meters: ride.elevationGain, units: units),
                             systemImage: "mountain.2")
                    StatTile("Calories", value: ride.caloriesBurned.formatted(), systemImage: "flame")
                }
            }
            .padding()
        }
        .navigationTitle(ride.startTime.formatted(date: .abbreviated, time: .omitted))
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { RidesScreen() }
        .environment(RideRepository.preview())
}
