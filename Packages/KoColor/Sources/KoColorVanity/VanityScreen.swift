import SwiftUI
import KoColorModel
import KoColorData
import KoColorUI

/// Opens an item from any list.
struct ItemLink: Hashable {
    let id: VanityItem.ID
}

/// The whole collection: what to use first, then everything by group.
public struct VanityScreen: View {
    public enum Shelf: String, CaseIterable, Identifiable {
        case beauty, wardrobe
        public var id: String { rawValue }
        var title: LocalizedStringKey { self == .beauty ? "Beauty" : "Wardrobe" }
        var groups: [ItemGroup] { self == .beauty ? ItemGroup.beauty : ItemGroup.wardrobe }
    }

    @Environment(VanityStore.self) private var store
    @State private var shelf = Shelf.beauty
    @State private var query = ""
    @State private var adding: VanityItem?
    @State private var created: ItemLink?

    public init() {}

    public var body: some View {
        // Search looks across both shelves; browsing shows one.
        let shown = store.items.filter { (!query.isEmpty || shelf.groups.contains($0.group)) && $0.matches(query) }
        let first = shelf == .beauty && query.isEmpty ? useFirst(shown) : []
        List {
            // Hidden while searching, because search covers both shelves.
            if query.isEmpty {
                Section {
                    Picker("Shelf", selection: $shelf) {
                        ForEach(Shelf.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
            }

            if !first.isEmpty {
                Section {
                    ForEach(first) { item in
                        NavigationLink(value: ItemLink(id: item.id)) { ItemRow(item: item) }
                    }
                } header: {
                    Label("Use First", systemImage: "clock.badge.exclamationmark")
                } footer: {
                    Text("Expired, or expiring within \(Freshness.warningDays) days.")
                }
            }

            ForEach(query.isEmpty ? shelf.groups : ItemGroup.allCases) { group in
                let items = shown.filter { $0.group == group }
                if !items.isEmpty {
                    Section {
                        ForEach(items) { item in
                            NavigationLink(value: ItemLink(id: item.id)) { ItemRow(item: item) }
                                .swipeActions(edge: .leading) {
                                    Button("Use", systemImage: "hand.tap") { store.use(item) }
                                        .tint(KoColorPalette.button)
                                }
                                .swipeActions(edge: .trailing) {
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        withAnimation { store.delete(item) }
                                    }
                                }
                        }
                    } header: {
                        Label(group.title, systemImage: group.systemImage)
                    }
                }
            }
        }
        .overlay {
            if shown.isEmpty {
                if !query.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    ContentUnavailableView {
                        Label(shelf == .beauty ? "No Makeup or Skincare Yet" : "No Clothes Yet",
                              systemImage: shelf == .beauty ? "paintpalette" : "tshirt")
                    } description: {
                        Text(shelf == .beauty
                             ? "Add what's in your makeup bag to track when it expires and what goes with your outfits."
                             : "Add clothes with a photo, and KoColor picks out their colors for matching.")
                    }
                    .padding(.top, 60)
                }
            }
        }
        .navigationTitle("Vanity")
        .searchable(text: $query, prompt: "Name, brand or color")
        .navigationDestination(for: ItemLink.self) { ItemDetailScreen(id: $0.id) }
        .navigationDestination(item: $created) { ItemDetailScreen(id: $0.id) }
        .safeAreaInset(edge: .bottom) {
            Button {
                adding = VanityItem(name: "", group: shelf == .beauty ? .lips : .tops)
            } label: {
                Label("Add Item", systemImage: "plus")
                    .font(.headline)
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.glassProminent)
            .tint(KoColorPalette.button)
            .controlSize(.large)
            .padding(.bottom, 8)
        }
        .sheet(item: $adding) { item in
            ItemEditor(item: item, isNew: true) { created = ItemLink(id: $0) }
        }
    }
}

/// Photo or swatch, name, brand, and freshness.
struct ItemRow: View {
    let item: VanityItem

    var body: some View {
        HStack(spacing: 12) {
            ItemImage(item: item, pixels: 150)
                .frame(width: 48, height: 48)
                .clipShape(.rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.headline)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    if let color = item.color {
                        Swatch(color, size: 12).accessibilityHidden(true)
                        Text(color.name)
                    }
                    if !item.brand.isEmpty {
                        Text(item.brand).lineLimit(1)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                FreshnessLabel(item.freshness())
                    .font(.caption.weight(.medium))
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack { VanityScreen() }
        .environment(VanityStore.preview())
}
