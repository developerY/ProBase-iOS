import SwiftUI
import KoColorModel
import KoColorData
import KoColorUI

/// One item: its color, freshness, use and what it goes with.
struct ItemDetailScreen: View {
    let id: VanityItem.ID
    @Environment(VanityStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var editing: VanityItem?
    @State private var confirmingDelete = false

    var body: some View {
        if let item = store.item(id: id) {
            content(item)
        } else {
            ContentUnavailableView("Item Deleted", systemImage: "trash")
        }
    }

    private func content(_ item: VanityItem) -> some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    ItemImage(item: item, pixels: 900)
                        .frame(height: 220)
                        .frame(maxWidth: .infinity)
                        .clipShape(.rect(cornerRadius: 18))
                    VStack(alignment: .leading, spacing: 4) {
                        Label(item.group.title, systemImage: item.group.systemImage)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text(item.name)
                            .font(.title.bold())
                            .accessibilityAddTraits(.isHeader)
                        if !item.brand.isEmpty {
                            Text(item.brand).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            if let color = item.color {
                Section("Color") {
                    HStack(spacing: 14) {
                        Swatch(color, size: 54)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(color.name).font(.headline)
                            Text("\(color.temperature.title) · \(color.hex)")
                                .font(.subheadline.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            if !item.group.isWardrobe || item.opened != nil || item.bestBefore != nil {
                Section {
                    FreshnessLabel(item.freshness())
                    if let opened = item.opened {
                        LabeledContent("Opened", value: opened.formatted(date: .abbreviated, time: .omitted))
                    } else if !item.group.isWardrobe {
                        Button("Mark Opened Today", systemImage: "seal") {
                            var changed = item
                            changed.opened = .now
                            store.save(changed)
                        }
                    }
                    if let months = item.paoMonths {
                        LabeledContent("Use Within") {
                            Text("^[\(months) month](inflect: true) after opening")
                        }
                    }
                    if let expiry = item.expiry() {
                        LabeledContent("Use By", value: expiry.formatted(date: .abbreviated, time: .omitted))
                    }
                } header: {
                    Text("Freshness")
                } footer: {
                    if item.paoMonths != nil {
                        Text("From the open-jar symbol on the package. Expiry is an estimate; if it smells or looks different, let it go.")
                    }
                }
            }

            Section("Use") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("^[\(item.uses) use](inflect: true)").font(.headline)
                        if let cost = item.costPerUse {
                            Text("\(Money.text(cost)) per use")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else if let price = item.price {
                            Text("Paid \(Money.text(price))")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button {
                        withAnimation { store.use(item) }
                    } label: {
                        Label("Used Today", systemImage: "hand.tap.fill")
                            // Keep the symbol white on the fuchsia button in light mode too.
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(KoColorPalette.button)
                }
            }

            if let color = item.color {
                GoesWithSection(item: item, color: color)
            }

            if !item.notes.isEmpty {
                Section("Notes") { Text(item.notes) }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Delete", systemImage: "trash") { confirmingDelete = true }
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { editing = item }
            }
        }
        .confirmationDialog("Delete “\(item.name)”?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Item", role: .destructive) {
                store.delete(item)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(item: $editing) { item in
            ItemEditor(item: item, isNew: false)
        }
    }
}

/// Other things in the collection that go with this item's color.
private struct GoesWithSection: View {
    @Environment(VanityStore.self) private var store
    let item: VanityItem
    let color: RGBColor

    var body: some View {
        let others = store.items.filter { $0.id != item.id }
        let groups = matches(for: color, in: others)
        Section {
            if groups.isEmpty {
                Text("Nothing else in your collection goes with this color yet.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(groups, id: \.harmony) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Label(group.harmony.title, systemImage: group.harmony.systemImage)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        ScrollView(.horizontal) {
                            HStack(spacing: 10) {
                                ForEach(group.items.prefix(12)) { match in
                                    NavigationLink(value: ItemLink(id: match.id)) {
                                        VStack(spacing: 4) {
                                            ItemImage(item: match, pixels: 160)
                                                .frame(width: 64, height: 64)
                                                .clipShape(.rect(cornerRadius: 12))
                                            Text(match.name)
                                                .font(.caption)
                                                .lineLimit(1)
                                                .frame(width: 72)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(Text(match.name))
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                    }
                    .padding(.vertical, 4)
                }
            }
        } header: {
            Text("Goes With")
        }
    }
}

#Preview {
    let store = VanityStore.preview()
    NavigationStack { ItemDetailScreen(id: store.items[0].id) }
        .environment(store)
}
