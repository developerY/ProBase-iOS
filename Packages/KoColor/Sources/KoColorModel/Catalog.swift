import Foundation

/// The KoColor catalog's table of contents: every pack and how to check it.
public struct CatalogManifest: Codable, Hashable, Sendable {
    public var manifestVersion: Int
    public var generatedAt: String?
    /// Names the key the manifest and its packs are signed with.
    public var keyID: String
    public var packs: [CatalogPack]

    public init(manifestVersion: Int, generatedAt: String?, keyID: String, packs: [CatalogPack]) {
        self.manifestVersion = manifestVersion
        self.generatedAt = generatedAt
        self.keyID = keyID
        self.packs = packs
    }

    enum CodingKeys: String, CodingKey {
        case manifestVersion = "manifest_version"
        case generatedAt = "generated_at"
        case keyID = "key_id"
        case packs
    }

    /// Packs to show: single-category packs first, then the complete collections.
    public var browsablePacks: [CatalogPack] {
        packs.sorted { ($0.isComplete ? 1 : 0, $0.name) < ($1.isComplete ? 1 : 0, $1.name) }
    }
}

/// A downloadable pack of products.
public struct CatalogPack: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var description: String
    public var version: Int
    public var publisher: String
    /// The pack file, relative to the catalog's base URL.
    public var endpoint: String
    public var itemCount: Int
    public var compressedSize: Int
    public var uncompressedSize: Int
    /// SHA-256 of the pack file, hex.
    public var sha256: String
    /// Ed25519 signature of the pack file, hex.
    public var signature: String
    public var compression: String
    public var heroImageURL: URL?

    public init(id: String, name: String, description: String, version: Int, publisher: String, endpoint: String,
                itemCount: Int, compressedSize: Int, uncompressedSize: Int, sha256: String, signature: String,
                compression: String, heroImageURL: URL?) {
        self.id = id
        self.name = name
        self.description = description
        self.version = version
        self.publisher = publisher
        self.endpoint = endpoint
        self.itemCount = itemCount
        self.compressedSize = compressedSize
        self.uncompressedSize = uncompressedSize
        self.sha256 = sha256
        self.signature = signature
        self.compression = compression
        self.heroImageURL = heroImageURL
    }

    enum CodingKeys: String, CodingKey {
        case id, name, description, version, publisher, endpoint, sha256, signature
        case itemCount = "item_count"
        case compressedSize = "compressed_size_bytes"
        case uncompressedSize = "uncompressed_size_bytes"
        case compression = "compression_algorithm"
        case heroImageURL = "hero_image_url"
    }

    /// The "complete" packs hold every product of their kind.
    public var isComplete: Bool { id.hasSuffix(".complete") }
}

/// What's inside a pack file once it's decompressed.
public struct CatalogPackContents: Codable, Sendable {
    public var cosmetics: [CatalogProduct]
    public var clothing: [CatalogProduct]

    public init(cosmetics: [CatalogProduct], clothing: [CatalogProduct]) {
        self.cosmetics = cosmetics
        self.clothing = clothing
    }

    public var products: [CatalogProduct] { cosmetics + clothing }
}

/// One product in the catalog, cosmetic or clothing.
public struct CatalogProduct: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var brand: String?
    public var macroCategory: String
    public var microCategory: String
    public var colorHex: String?
    public var shadeName: String?
    public var imageURL: URL?
    public var thumbnailURL: URL?
    public var price: Double?
    /// Size or volume, such as "15g" or "Size S".
    public var volume: String?
    /// Period after opening, in months.
    public var paoMonths: Int?
    /// Ingredients for cosmetics, materials for clothing.
    public var ingredients: [String]?
    public var isVegan: Bool?
    public var isCrueltyFree: Bool?
    public var finish: String?
    public var notes: String?

    enum CodingKeys: String, CodingKey {
        case id, name, brand, price, volume, ingredients, finish, notes
        case macroCategory = "macro_category"
        case microCategory = "micro_category"
        case colorHex = "color_hex"
        case shadeName = "shade_name"
        case imageURL = "image_url"
        case thumbnailURL = "thumbnail_url"
        case paoMonths = "pao_months"
        case isVegan = "is_vegan"
        case isCrueltyFree = "is_cruelty_free"
    }

    public init(id: String, name: String, brand: String? = nil, macroCategory: String, microCategory: String,
                colorHex: String? = nil, shadeName: String? = nil, imageURL: URL? = nil, thumbnailURL: URL? = nil,
                price: Double? = nil, volume: String? = nil, paoMonths: Int? = nil, ingredients: [String]? = nil,
                isVegan: Bool? = nil, isCrueltyFree: Bool? = nil, finish: String? = nil, notes: String? = nil) {
        self.id = id
        self.name = name
        self.brand = brand
        self.macroCategory = macroCategory
        self.microCategory = microCategory
        self.colorHex = colorHex
        self.shadeName = shadeName
        self.imageURL = imageURL
        self.thumbnailURL = thumbnailURL
        self.price = price
        self.volume = volume
        self.paoMonths = paoMonths
        self.ingredients = ingredients
        self.isVegan = isVegan
        self.isCrueltyFree = isCrueltyFree
        self.finish = finish
        self.notes = notes
    }

    public var color: RGBColor? { colorHex.flatMap(RGBColor.init(hex:)) }

    public var isClothing: Bool { macroCategory == "APPAREL" }

    /// "LIP_CARE" becomes "Lip Care".
    public var kind: String {
        microCategory.split(separator: "_").map { $0.lowercased().capitalized }.joined(separator: " ")
    }

    /// Where the product goes in the vanity.
    public var group: ItemGroup {
        switch macroCategory {
        case "COMPLEXION": return .face
        case "DIMENSION": return .cheeks
        case "EYES": return .eyes
        case "LIPS": return .lips
        case "NAILS": return .nails
        case "PREP": return microCategory == "LIP_CARE" ? .lips : .skincare
        case "FRAGRANCE": return .fragrance
        case "HAIR": return .hair
        case "HYGIENE", "ORAL", "GROOMING": return .body
        case "TOOLS": return .tools
        case "APPAREL":
            switch microCategory {
            case "PANTS", "SKIRT", "SHORTS": return .bottoms
            case "DRESS", "ONE_PIECE": return .dresses
            case "OUTERWEAR": return .outerwear
            case "SHOES": return .shoes
            case "SHIRT", "ACTIVEWEAR", "TOP": return .tops
            default: return .accessories
            }
        default: return .accessories
        }
    }

    public func matches(_ query: String) -> Bool {
        let terms = query.split(whereSeparator: \.isWhitespace)
        guard !terms.isEmpty else { return true }
        let text = [name, brand ?? "", shadeName ?? "", kind, group.title].joined(separator: "\n")
        return terms.allSatisfy { text.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    /// A new vanity item for this product, with its shade, size and catalog ID in the notes.
    public func vanityItem(added: Date = .now) -> VanityItem {
        var lines: [String] = []
        if let shadeName, !shadeName.isEmpty, shadeName != name { lines.append(String(localized: "Shade: \(shadeName)")) }
        if let volume, !volume.isEmpty { lines.append(String(localized: "Size: \(volume)")) }
        lines.append(String(localized: "From the KoColor catalog"))
        return VanityItem(
            name: name, brand: brand ?? "", group: group, color: color, notes: lines.joined(separator: "\n"),
            added: added, paoMonths: paoMonths ?? group.typicalPAOMonths,
            price: price.map { Decimal(string: String(format: "%.2f", $0)) ?? Decimal($0) }, catalogID: id)
    }
}
