import SwiftUI
import PhotoDoData
import PhotoDoProjects
import PhotoDoSettings

/// The app's tabs. Owns the single `PhotoDoStore` and shares it through the environment.
public struct PhotoDoRootView: View {
    @State private var store: PhotoDoStore

    public init() {
        _store = State(initialValue: PhotoDoStore())
    }

    init(store: PhotoDoStore) {
        _store = State(initialValue: store)
    }

    public var body: some View {
        TabView {
            Tab("Home", systemImage: "camera.viewfinder") {
                NavigationStack { HomeScreen() }
            }
            Tab("Projects", systemImage: "checklist") {
                NavigationStack { ProjectsScreen() }
            }
            Tab("Settings", systemImage: "gearshape.fill") {
                NavigationStack { SettingsScreen() }
            }
        }
        .environment(store)
    }
}

#Preview {
    PhotoDoRootView(store: .preview())
}
