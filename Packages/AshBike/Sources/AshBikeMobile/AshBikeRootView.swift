import SwiftUI
import AshBikeData
import AshBikeTracking
import AshBikeHome
import AshBikeRides
import AshBikeSettings

/// Top-level navigation for the AshBike app.
/// Each tab owns its own NavigationStack so tabs keep independent back stacks.
public struct AshBikeRootView: View {
    private enum Section: Int, Hashable {
        case ride, rides, settings
    }

    @State private var repository: RideRepository
    @State private var tracker: RideTracker
    @State private var selection: Section

    public init() {
        var repository = RideRepository()
        var selection = Section.ride
        #if DEBUG
        // App Store screenshots: `-AshBikeSampleData` starts with sample rides in memory (the real
        // store is untouched), and `-AshBikeTab 0...2` opens a tab. Debug builds only.
        // The same switches can come from the environment (`AshBikeSampleData=1`, `AshBikeTab=1`),
        // because `simctl launch` doesn't always pass arguments through.
        let arguments = ProcessInfo.processInfo.arguments
        let environment = ProcessInfo.processInfo.environment
        if arguments.contains("-AshBikeSampleData") || environment["AshBikeSampleData"] != nil {
            repository = .preview()
        }
        let tabArgument = arguments.firstIndex(of: "-AshBikeTab")
            .flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
        if let raw = (tabArgument ?? environment["AshBikeTab"]).flatMap(Int.init),
           let tab = Section(rawValue: raw) {
            selection = tab
        }
        #endif
        self.init(repository: repository, selection: selection)
    }

    init(repository: RideRepository) {
        self.init(repository: repository, selection: .ride)
    }

    private init(repository: RideRepository, selection: Section) {
        _repository = State(initialValue: repository)
        _tracker = State(initialValue: RideTracker(repository: repository))
        _selection = State(initialValue: selection)
    }

    public var body: some View {
        TabView(selection: $selection) {
            Tab("Ride", systemImage: "bicycle", value: .ride) {
                NavigationStack { HomeScreen() }
            }
            Tab("Rides", systemImage: "list.bullet", value: .rides) {
                NavigationStack { RidesScreen() }
            }
            Tab("Settings", systemImage: "gearshape", value: .settings) {
                NavigationStack { SettingsScreen() }
            }
        }
        .environment(repository)
        .environment(tracker)
        .alert(
            alertTitle,
            isPresented: Binding(get: { repository.problem != nil }, set: { if !$0 { repository.problem = nil } }),
            presenting: repository.problem
        ) { _ in
            Button("OK") {}
        } message: { problem in
            Text(alertMessage(for: problem))
        }
    }

    private var alertTitle: LocalizedStringKey {
        repository.problem == .couldNotSave ? "Couldn't Save" : "Couldn't Open Your Rides"
    }

    private func alertMessage(for problem: StorageProblem) -> LocalizedStringKey {
        switch problem {
        case .couldNotOpen where repository.isTemporary:
            "Your saved rides couldn't be opened. They haven't been deleted, but rides you record now won't be kept after you close AshBike. Rides saved to Apple Health are still there.\n\nClose AshBike and open it again. If this keeps happening, restart your device or email Developer@ZoeWave.com."
        case .couldNotOpen:
            "Some of your saved rides couldn't be read, so they may be missing from this list. They haven't been deleted.\n\nClose AshBike and open it again. If this keeps happening, email Developer@ZoeWave.com."
        case .couldNotSave:
            "Your last change wasn't saved. Check that your device has free storage, then try again."
        }
    }
}

#Preview {
    AshBikeRootView(repository: .preview())
}
