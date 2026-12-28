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

#Preview {
    NavigationStack { RidesScreen() }
        .environment(RideRepository.preview())
}
