import SwiftUI
import PhotoDoData
import PhotoDoProjects
import PhotoDoSettings

/// The app's tabs. Owns the single `PhotoDoStore` and shares it through the environment.
public struct PhotoDoRootView: View {
    private enum Section: Int, Hashable {
        case home, projects, settings
    }

    @State private var store: PhotoDoStore
    @State private var selection: Section

    public init() {
        var store: PhotoDoStore?
        var selection = Section.home
        #if DEBUG
        // App Store screenshots, Debug builds only. Set in the scheme or with `SIMCTL_CHILD_`:
        // `PhotoDoSampleData=1` starts with sample projects in memory (saved projects are untouched),
        // `PhotoDoSamplePhotos=<folder>` attaches photos from a folder on the Mac to them, and
        // `PhotoDoTab=0...2` opens a tab.
        let environment = ProcessInfo.processInfo.environment
        if environment["PhotoDoSampleData"] != nil {
            store = .preview(photoFolder: environment["PhotoDoSamplePhotos"].map { URL(filePath: $0) })
        }
        if let raw = environment["PhotoDoTab"].flatMap(Int.init), let tab = Section(rawValue: raw) {
            selection = tab
        }
        #endif
        self.init(store: store ?? PhotoDoStore(), selection: selection)
    }

    init(store: PhotoDoStore) {
        self.init(store: store, selection: .home)
    }

    private init(store: PhotoDoStore, selection: Section) {
        _store = State(initialValue: store)
        _selection = State(initialValue: selection)
    }

    public var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "camera.viewfinder", value: .home) {
                NavigationStack { HomeScreen() }
            }
            Tab("Projects", systemImage: "checklist", value: .projects) {
                NavigationStack { ProjectsScreen() }
            }
            Tab("Settings", systemImage: "gearshape.fill", value: .settings) {
                NavigationStack { SettingsScreen() }
            }
        }
        .environment(store)
        .alert(
            store.problem == .couldNotSave ? "Couldn't Save" : "Couldn't Open Your Projects",
            isPresented: Binding(get: { store.problem != nil }, set: { if !$0 { store.problem = nil } }),
            presenting: store.problem
        ) { _ in
            Button("OK") {}
        } message: { problem in
            switch problem {
            case .couldNotOpen:
                Text("PhotoDo couldn't open the projects saved on this device. They haven't been deleted. Until they open again, anything you add won't be kept after you close PhotoDo. Close PhotoDo and open it again. If this keeps happening, email Developer@ZoeWave.com, and don't delete the app, because that deletes your projects.")
            case .couldNotSave:
                Text("Your last change couldn't be saved. Check that your device has free storage, then try again.")
            }
        }
    }
}

#Preview {
    PhotoDoRootView(store: .preview())
}
