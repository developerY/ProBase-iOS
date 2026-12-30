import SwiftUI
import KoColorModel
import KoColorData
import KoColorUI

public struct SettingsScreen: View {
    @Environment(VanityStore.self) private var store
    @State private var confirmingDelete = false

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
                Label("Match reads the main colors of a photo on this iPhone.", systemImage: "paintpalette")
            } header: {
                Text("Tips")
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
                Text("Your collection and photos are stored only on this iPhone. KoColor has no account, no servers and no analytics. Expiry dates are estimates; always check the package.")
            }

            if let error = store.lastError {
                Section("Problem") { Text(error).foregroundStyle(.red) }
            }
        }
        .navigationTitle("Settings")
    }
}

#Preview {
    NavigationStack { SettingsScreen() }
        .environment(VanityStore.preview())
}
