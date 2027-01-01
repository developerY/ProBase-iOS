import Foundation
import Observation
import os
import KoColorModel

/// The KoColor catalog for the screens: the pack list, each pack's products, and search.
@MainActor
@Observable
public final class CatalogStore {
    public private(set) var manifest: CatalogManifest?
    public private(set) var isLoadingManifest = false
    public private(set) var manifestError: String?

    /// Products by pack ID, once loaded.
    public private(set) var products: [CatalogPack.ID: [CatalogProduct]] = [:]
    public private(set) var loadingPacks: Set<CatalogPack.ID> = []
    public private(set) var packErrors: [CatalogPack.ID: String] = [:]

    private let source: any CatalogSource
    private static let logger = Logger(subsystem: "com.zoewave.probase.kocolor", category: "Catalog")

    public init(source: any CatalogSource = CatalogClient()) {
        self.source = source
    }

    public var packs: [CatalogPack] { manifest?.browsablePacks ?? [] }

    /// Every product from the packs loaded so far, each once.
    public var allProducts: [CatalogProduct] {
        var seen = Set<String>()
        return products.values.joined().filter { seen.insert($0.id).inserted }.sorted { $0.name < $1.name }
    }

    public func loadManifest(force: Bool = false) async {
        guard force || manifest == nil, !isLoadingManifest else { return }
        isLoadingManifest = true
        defer { isLoadingManifest = false }
        do {
            manifest = try await source.manifest()
            manifestError = nil
        } catch is CancellationError {
        } catch {
            manifestError = error.localizedDescription
            Self.logger.error("Catalog manifest failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    public func load(_ pack: CatalogPack) async {
        guard products[pack.id] == nil, !loadingPacks.contains(pack.id), let keyID = manifest?.keyID else { return }
        loadingPacks.insert(pack.id)
        defer { loadingPacks.remove(pack.id) }
        do {
            let contents = try await source.contents(of: pack, keyID: keyID)
            products[pack.id] = contents.products.sorted { $0.name < $1.name }
            packErrors[pack.id] = nil
        } catch is CancellationError {
        } catch {
            packErrors[pack.id] = error.localizedDescription
            Self.logger.error("Catalog pack failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Loads the complete packs, which hold every product, for search.
    public func loadEverything() async {
        await loadManifest()
        for pack in packs where pack.isComplete {
            await load(pack)
        }
    }

    /// Deletes the downloaded catalog; it's downloaded again the next time Discover opens.
    public func clearDownloads() {
        (source as? CatalogClient)?.clearCache()
        manifest = nil
        manifestError = nil
        products = [:]
        packErrors = [:]
    }

    public func search(_ query: String) -> [CatalogProduct] {
        allProducts.filter { $0.matches(query) }
    }
}

/// A small built-in catalog, for previews and tests.
public struct SampleCatalogSource: CatalogSource {
    public init() {}

    public static let pack = CatalogPack(
        id: "sample-lips", name: "Lip Studio", description: "Lipsticks and glosses.", version: 1,
        publisher: "KoColor", endpoint: "sample.kpkg", itemCount: 3, compressedSize: 0, uncompressedSize: 0,
        sha256: "", signature: "", compression: "zstd", heroImageURL: nil)

    public static let products = [
        CatalogProduct(id: "sample-1", name: "Velvet Rouge Lipstick", brand: "KoColor", macroCategory: "LIPS",
                       microCategory: "LIPSTICK", colorHex: "#A50F2D", shadeName: "Cherry Velvet", price: 24, volume: "3.5g",
                       paoMonths: 12, ingredients: ["Castor Oil", "Candelilla Wax"], isVegan: true),
        CatalogProduct(id: "sample-2", name: "Peach Glow Gloss", brand: "KoColor", macroCategory: "LIPS",
                       microCategory: "LIP_GLOSS", colorHex: "#F4A582", shadeName: "Peach", price: 18, volume: "6ml"),
        CatalogProduct(id: "sample-3", name: "Linen Trench Coat", brand: "KoColor", macroCategory: "APPAREL",
                       microCategory: "OUTERWEAR", colorHex: "#C8B48C", shadeName: "Sand", price: 180, volume: "Size M",
                       ingredients: ["100% Linen"]),
    ]

    public func manifest() async throws -> CatalogManifest {
        CatalogManifest(manifestVersion: 1, generatedAt: nil, keyID: "sample", packs: [Self.pack])
    }

    public func contents(of pack: CatalogPack, keyID: String) async throws -> CatalogPackContents {
        CatalogPackContents(cosmetics: Array(Self.products.prefix(2)), clothing: [Self.products[2]])
    }
}
