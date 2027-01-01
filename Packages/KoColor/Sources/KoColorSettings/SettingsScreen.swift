import SwiftUI
import KoColorModel
import KoColorData
import KoColorUI

public struct SettingsScreen: View {
    @Environment(VanityStore.self) private var store
    @Environment(CatalogStore.self) private var catalog
    @State private var confirmingDelete = false
    @State private var catalogCleared = false

    public init() {}

    public var body: some View {
        let beauty = store.items.filter { !$0.group.isWardrobe }
        let wardrobe = store.items.filter(\.group.isWardrobe)
        let expired = beauty.filter { if case .expired = $0.freshness() { true } else { false } }
        Form {
            Section("Collection") {
                LabeledContent("Beauty", value: beauty.count.formatted())
                LabeledContent("Wardrobe", value: wardrobe.count.formatted())
                LabeledContent("Expired", value: expired.count.formatted())
                LabeledContent("Total Uses", value: store.items.reduce(0) { $0 + $1.uses }.formatted())
            }

            Section {
                Label("Swipe right on an item to count a use.", systemImage: "hand.tap")
                Label("Products count as opened the first time you use them.", systemImage: "seal")
                Label("Add a photo of a product's label, and KoColor fills in the details.", systemImage: "text.viewfinder")
                Label("Match reads the main colors of a photo on this device.", systemImage: "paintpalette")
            } header: {
                Text("Tips")
            }

            Section {
                Button(catalogCleared ? "Catalog Cleared" : "Clear Downloaded Catalog", systemImage: "arrow.down.circle.dotted") {
                    catalog.clearDownloads()
                    catalogCleared = true
                }
                .disabled(catalogCleared)
            } header: {
                Text("Catalog")
            } footer: {
                Text("Discover downloads the KoColor catalog and its product photos, and keeps them for offline browsing. Clearing frees the space; it downloads again when you open Discover.")
            }

            Section {
                Button("Delete All Items", role: .destructive) { confirmingDelete = true }
                    .disabled(store.items.isEmpty)
                    .confirmationDialog("Delete every item and photo?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                        Button("Delete All", role: .destructive) { store.deleteAll() }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("This can't be undone.")
                    }
            } footer: {
                Text("Your collection and photos are stored only on this device. KoColor has no account, no ads and no analytics, and nothing about you is sent anywhere. Expiry dates are estimates; always check the package.")
            }

            Section {
                Link("Privacy Policy", destination: URL(string: "https://github.com/developerY/ProBase-iOS/blob/main/docs/kocolor/PrivacyPolicy.md")!)
                Link("Support", destination: URL(string: "https://github.com/developerY/ProBase-iOS/blob/main/docs/kocolor/Support.md")!)
                LabeledContent("Version", value: Self.version)
            } header: {
                Text("About")
            } footer: {
                Text("KoColor by ZoeWave")
            }

            if let error = store.lastError {
                Section("Problem") { Text(error).foregroundStyle(.red) }
            }
        }
        .navigationTitle("Settings")
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}

#Preview {
    NavigationStack { SettingsScreen() }
        .environment(VanityStore.preview())
        .environment(CatalogStore(source: SampleCatalogSource()))
}
