import SwiftUI
import KoColorModel
import KoColorData
import KoColorUI

/// The KoColor catalog: packs of products to browse and add to the vanity.
public struct DiscoverScreen: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var query = ""
    @State private var selected: CatalogProduct?

    public init() {}

    public var body: some View {
        Group {
            if !query.isEmpty {
                SearchResults(query: query, selected: $selected)
            } else if catalog.packs.isEmpty {
                if let error = catalog.manifestError {
                    ContentUnavailableView {
                        Label("Catalog Unavailable", systemImage: "shippingbox")
                    } description: {
                        Text(error)
                    } actions: {
                        Button("Try Again") { Task { await catalog.loadManifest(force: true) } }
                            .buttonStyle(.borderedProminent)
                            .tint(KoColorPalette.button)
                    }
                } else {
                    ProgressView("Loading the catalog…")
                }
            } else {
                packGallery
            }
        }
        .navigationTitle("Discover")
        .searchable(text: $query, prompt: "Products, shades or brands")
        .task { await catalog.loadManifest() }
        .task(id: query.isEmpty) {
            if !query.isEmpty { await catalog.loadEverything() }
        }
        .navigationDestination(for: CatalogPack.self) { PackScreen(pack: $0) }
        .sheet(item: $selected) { ProductSheet(product: $0) }
    }

    private var packGallery: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Curated packs of makeup, skincare and clothes. Add what you own to your vanity, with its shade and expiry already filled in.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: sizeClass == .regular ? 240 : 160), spacing: 12)], spacing: 12) {
                    ForEach(catalog.packs) { pack in
                        NavigationLink(value: pack) { PackCard(pack: pack) }
                            .buttonStyle(.plain)
                    }
                }
                Text("Catalog by KoColor. Product photos load from KoColor's servers.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .refreshable { await catalog.loadManifest(force: true) }
    }
}

// MARK: - Packs

private struct PackCard: View {
    let pack: CatalogPack

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CatalogImage(url: pack.heroImageURL)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 2) {
                Text(pack.name)
                    .font(.headline)
                    .lineLimit(2)
                Text("^[\(pack.itemCount) product](inflect: true)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}

/// One pack's products, with a way to add them all.
struct PackScreen: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(VanityStore.self) private var vanity
    @Environment(\.horizontalSizeClass) private var sizeClass
    let pack: CatalogPack
    @State private var selected: CatalogProduct?
    @State private var confirmingAddAll = false
    @State private var adding = false

    var body: some View {
        let products = catalog.products[pack.id] ?? []
        let owned = Set(vanity.items.compactMap(\.catalogID))
        let missing = products.filter { !owned.contains($0.id) }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if !pack.description.isEmpty {
                    Text(pack.description)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let error = catalog.packErrors[pack.id], products.isEmpty {
                    ContentUnavailableView {
                        Label("Pack Unavailable", systemImage: "shippingbox")
                    } description: {
                        Text(error)
                    }
                } else if products.isEmpty {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 200)
                }
                ProductGrid(products: products, owned: owned, selected: $selected)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(pack.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await catalog.load(pack) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add All", systemImage: "square.and.arrow.down.on.square") { confirmingAddAll = true }
                    .disabled(missing.isEmpty || adding)
                    .confirmationDialog("Add ^[\(missing.count) product](inflect: true) to your vanity?",
                                        isPresented: $confirmingAddAll, titleVisibility: .visible) {
                        Button("Add All") {
                            adding = true
                            Task {
                                await CatalogAdder.add(missing, to: vanity)
                                adding = false
                            }
                        }
                    } message: {
                        Text("Only products you don't already have are added. You can delete any of them later.")
                    }
            }
        }
        .overlay {
            if adding {
                ProgressView("Adding…")
                    .padding()
                    .background(.regularMaterial, in: .rect(cornerRadius: 16))
            }
        }
        .sheet(item: $selected) { ProductSheet(product: $0) }
    }
}

// MARK: - Products

private struct SearchResults: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(VanityStore.self) private var vanity
    let query: String
    @Binding var selected: CatalogProduct?

    var body: some View {
        let results = catalog.search(query)
        ScrollView {
            ProductGrid(products: results, owned: Set(vanity.items.compactMap(\.catalogID)), selected: $selected)
                .padding()
        }
        .overlay {
            if results.isEmpty {
                if catalog.allProducts.isEmpty {
                    ProgressView("Searching the catalog…")
                } else {
                    ContentUnavailableView.search(text: query)
                }
            }
        }
    }
}

private struct ProductGrid: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    let products: [CatalogProduct]
    let owned: Set<String>
    @Binding var selected: CatalogProduct?

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: sizeClass == .regular ? 200 : 150), spacing: 12)], spacing: 12) {
            ForEach(products) { product in
                Button { selected = product } label: {
                    ProductCard(product: product, isOwned: owned.contains(product.id))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct ProductCard: View {
    let product: CatalogProduct
    let isOwned: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CatalogImage(url: product.thumbnailURL, color: product.color)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 12))
                .overlay(alignment: .topTrailing) {
                    if isOwned {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title3)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, KoColorPalette.button)
                            .padding(6)
                            .accessibilityLabel("In your vanity")
                    }
                }
            Text(product.name)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2, reservesSpace: true)
            HStack(spacing: 6) {
                if let color = product.color { Swatch(color, size: 12).accessibilityHidden(true) }
                Text(product.shadeName ?? product.kind)
                    .lineLimit(1)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(8)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows details")
    }
}

/// A product's details, and adding it to the vanity.
struct ProductSheet: View {
    @Environment(VanityStore.self) private var vanity
    @Environment(\.dismiss) private var dismiss
    let product: CatalogProduct
    @State private var adding = false

    var body: some View {
        let isOwned = vanity.items.contains { $0.catalogID == product.id }
        NavigationStack {
            List {
                Section {
                    CatalogImage(url: product.imageURL ?? product.thumbnailURL, color: product.color)
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: 420)
                        .clipShape(.rect(cornerRadius: 16))
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(product.name).font(.title2.bold())
                        Text([product.brand, product.kind].compactMap { $0 }.joined(separator: " · "))
                            .foregroundStyle(.secondary)
                    }
                    if let color = product.color {
                        LabeledContent("Shade") {
                            HStack(spacing: 8) {
                                Text(product.shadeName ?? color.name)
                                Swatch(color, size: 20)
                            }
                        }
                    }
                    if let volume = product.volume, !volume.isEmpty { LabeledContent("Size", value: volume) }
                    if let price = product.price {
                        LabeledContent("List Price", value: price.formatted(.currency(code: "USD")))
                    }
                    if let months = product.paoMonths ?? product.group.typicalPAOMonths {
                        LabeledContent("Use Within", value: String(localized: "^[\(months) month](inflect: true) of opening"))
                    }
                    LabeledContent("Goes In", value: product.group.title)
                }
                let badges = [product.isVegan == true ? String(localized: "Vegan") : nil,
                              product.isCrueltyFree == true ? String(localized: "Cruelty-Free") : nil].compactMap { $0 }
                if !badges.isEmpty {
                    Section {
                        ForEach(badges, id: \.self) { Label($0, systemImage: "leaf.fill").foregroundStyle(.primary) }
                    }
                }
                if let ingredients = product.ingredients, !ingredients.isEmpty {
                    Section(product.isClothing ? "Materials" : "Key Ingredients") {
                        Text(ingredients.joined(separator: ", "))
                    }
                }
            }
            .navigationTitle(product.kind)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    adding = true
                    Task {
                        await CatalogAdder.add([product], to: vanity, fullSizePhotos: true)
                        adding = false
                    }
                } label: {
                    Label(isOwned ? "In Your Vanity" : "Add to Vanity", systemImage: isOwned ? "checkmark" : "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.glassProminent)
                .tint(KoColorPalette.button)
                .controlSize(.large)
                .disabled(isOwned || adding)
                .padding()
            }
        }
    }
}

// MARK: - Helpers

/// A catalog photo, loaded only from KoColor's own servers, over the product's color.
struct CatalogImage: View {
    let url: URL?
    var color: RGBColor?

    var body: some View {
        Rectangle()
            .fill(color?.color.gradient ?? Color.gray.opacity(0.15).gradient)
            .overlay {
                if CatalogTrust.isTrusted(url) {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else if phase.error == nil {
                            ProgressView()
                        }
                    }
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// Adds catalog products to the vanity, each with its photo.
enum CatalogAdder {
    static func add(_ products: [CatalogProduct], to vanity: VanityStore, fullSizePhotos: Bool = false) async {
        for product in products where !vanity.items.contains(where: { $0.catalogID == product.id }) {
            var item = product.vanityItem()
            // Catalog prices are US list prices; keep them only for people who use dollars.
            if Money.currencyCode != "USD" { item.price = nil }
            vanity.save(item)
            let url = fullSizePhotos ? (product.imageURL ?? product.thumbnailURL) : product.thumbnailURL
            if let photo = await photo(from: url) { vanity.setPhoto(photo, for: item.id) }
        }
    }

    /// The photo as a JPEG, the same as a photo the person takes.
    private static func photo(from url: URL?) async -> Data? {
        guard let url, CatalogTrust.isTrusted(url),
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let image = UIImage(data: data) else { return nil }
        return await PhotoTools.jpeg(image)
    }
}

#Preview {
    NavigationStack { DiscoverScreen() }
        .environment(CatalogStore(source: SampleCatalogSource()))
        .environment(VanityStore.preview())
}
