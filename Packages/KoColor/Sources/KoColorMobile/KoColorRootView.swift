import SwiftUI
import KoColorCatalog
import KoColorData
import KoColorMatch
import KoColorSettings
import KoColorVanity

/// The app's tabs. Owns the single `VanityStore` and `CatalogStore`, shared through the environment.
public struct KoColorRootView: View {
    enum Section: String, Hashable {
        case vanity, discover, match, settings
    }

    @State private var store: VanityStore
    @State private var catalog: CatalogStore
    @State private var section: Section = KoColorRootView.launchSection

    public init() {
        #if DEBUG
        // Screenshots: `KoColorSampleData=1` shows a sample collection, kept in memory only.
        if ProcessInfo.processInfo.environment["KoColorSampleData"] == "1" {
            _store = State(initialValue: VanityStore.preview())
            _catalog = State(initialValue: CatalogStore())
            return
        }
        #endif
        _store = State(initialValue: VanityStore())
        _catalog = State(initialValue: CatalogStore())
    }

    init(store: VanityStore, catalog: CatalogStore = CatalogStore(source: SampleCatalogSource())) {
        _store = State(initialValue: store)
        _catalog = State(initialValue: catalog)
    }

    /// The first tab. Debug builds can pick one with `KoColorTab` (for screenshots).
    private static var launchSection: Section {
        #if DEBUG
        ProcessInfo.processInfo.environment["KoColorTab"].flatMap(Section.init(rawValue:)) ?? .vanity
        #else
        .vanity
        #endif
    }

    public var body: some View {
        TabView(selection: $section) {
            Tab("Vanity", systemImage: "square.stack.3d.up.fill", value: .vanity) {
                NavigationStack { VanityScreen() }
            }
            Tab("Discover", systemImage: "sparkles.rectangle.stack", value: .discover) {
                NavigationStack { DiscoverScreen() }
            }
            Tab("Match", systemImage: "paintpalette.fill", value: .match) {
                NavigationStack { MatchScreen() }
            }
            Tab("Settings", systemImage: "gearshape.fill", value: .settings) {
                NavigationStack { SettingsScreen() }
            }
        }
        .environment(store)
        .environment(catalog)
    }
}

#Preview {
    KoColorRootView(store: .preview())
}
