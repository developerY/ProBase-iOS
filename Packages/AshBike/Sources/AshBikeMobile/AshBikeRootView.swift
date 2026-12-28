import SwiftUI
import AshBikeData
import AshBikeTracking
import AshBikeHome
import AshBikeRides
import AshBikeSettings

/// Top-level navigation for the AshBike iPhone app.
/// Each tab owns its own NavigationStack so tabs keep independent back stacks.
public struct AshBikeRootView: View {
    @State private var repository: RideRepository
    @State private var tracker: RideTracker

    public init(repository: RideRepository = RideRepository()) {
        _repository = State(initialValue: repository)
        _tracker = State(initialValue: RideTracker(repository: repository))
    }

    public var body: some View {
        TabView {
            Tab("Ride", systemImage: "bicycle") {
                NavigationStack { HomeScreen() }
            }
            Tab("Rides", systemImage: "list.bullet") {
                NavigationStack { RidesScreen() }
            }
            Tab("Settings", systemImage: "gearshape") {
                NavigationStack { SettingsScreen() }
            }
        }
        .environment(repository)
        .environment(tracker)
    }
}

#Preview {
    AshBikeRootView(repository: .preview())
}
