import SwiftUI
import KoColorData
import KoColorMatch
import KoColorSettings
import KoColorVanity

/// The app's tabs. Owns the single `VanityStore` and shares it through the environment.
public struct KoColorRootView: View {
    @State private var store: VanityStore

    public init() {
        _store = State(initialValue: VanityStore())
    }

    init(store: VanityStore) {
        _store = State(initialValue: store)
    }

    public var body: some View {
        TabView {
            Tab("Vanity", systemImage: "square.stack.3d.up.fill") {
                NavigationStack { VanityScreen() }
            }
            Tab("Match", systemImage: "paintpalette.fill") {
                NavigationStack { MatchScreen() }
            }
            Tab("Settings", systemImage: "gearshape.fill") {
                NavigationStack { SettingsScreen() }
            }
        }
        .environment(store)
    }
}

#Preview {
    KoColorRootView(store: .preview())
}
