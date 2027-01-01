import Foundation

/// Where an item belongs: makeup and skincare, or clothes and accessories.
public enum ItemGroup: String, CaseIterable, Identifiable, Codable, Sendable {
    case face, cheeks, eyes, lips, nails, skincare, hair, body, fragrance, tools
    case tops, bottoms, dresses, outerwear, shoes, accessories

    public var id: String { rawValue }

    public var isWardrobe: Bool {
        switch self {
        case .tops, .bottoms, .dresses, .outerwear, .shoes, .accessories: true
        default: false
        }
    }

    public static var beauty: [ItemGroup] { allCases.filter { !$0.isWardrobe } }
    public static var wardrobe: [ItemGroup] { allCases.filter(\.isWardrobe) }

    public var title: String {
        switch self {
        case .face: String(localized: "Face")
        case .cheeks: String(localized: "Cheeks")
        case .eyes: String(localized: "Eyes")
        case .lips: String(localized: "Lips")
        case .nails: String(localized: "Nails")
        case .skincare: String(localized: "Skincare")
        case .hair: String(localized: "Hair")
        case .body: String(localized: "Body & Care")
        case .tools: String(localized: "Tools")
        case .fragrance: String(localized: "Fragrance")
        case .tops: String(localized: "Tops")
        case .bottoms: String(localized: "Bottoms")
        case .dresses: String(localized: "Dresses")
        case .outerwear: String(localized: "Outerwear")
        case .shoes: String(localized: "Shoes")
        case .accessories: String(localized: "Accessories")
        }
    }

    public var systemImage: String {
        switch self {
        case .face: "face.smiling"
        case .cheeks: "circle.hexagongrid.fill"
        case .eyes: "eye.fill"
        case .lips: "mouth.fill"
        case .nails: "hand.raised.fill"
        case .skincare: "drop.fill"
        case .hair: "comb.fill"
        case .body: "bubbles.and.sparkles.fill"
        case .tools: "paintbrush.pointed.fill"
        case .fragrance: "sparkles"
        case .tops: "tshirt.fill"
        case .bottoms: "figure.walk"
        case .dresses: "figure.stand.dress"
        case .outerwear: "cloud.snow.fill"
        case .shoes: "shoe.fill"
        case .accessories: "bag.fill"
        }
    }

    /// A typical "period after opening" in months, as printed on the jar symbol.
    public var typicalPAOMonths: Int? {
        switch self {
        case .eyes: 6
        case .lips: 12
        case .face, .cheeks: 12
        case .skincare: 12
        case .hair, .body: 12
        case .nails: 18
        case .fragrance: 36
        default: nil
        }
    }
}

/// How fresh a product is.
public enum Freshness: Equatable, Sendable {
    /// No expiry known.
    case unknown
    case fresh(daysLeft: Int)
    /// Within the warning window.
    case soon(daysLeft: Int)
    case expired(daysAgo: Int)

    /// Days before expiry when a product counts as "soon".
    public static let warningDays = 30
}

/// Something in your vanity or wardrobe.
public struct VanityItem: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var brand: String
    public var group: ItemGroup
    /// The main color, or `nil` for colorless things like serums.
    public var color: RGBColor?
    public var notes: String
    public var added: Date
    /// When the product was first opened; starts the period-after-opening clock.
    public var opened: Date?
    /// Period after opening, in months.
    public var paoMonths: Int?
    /// The date printed on the package, if any.
    public var bestBefore: Date?
    public var price: Decimal?
    public var uses: Int
    /// Set by the store; the image itself is loaded on demand.
    public var hasPhoto: Bool
    /// The KoColor catalog product this came from, if any.
    public var catalogID: String?

    public init(id: UUID = UUID(), name: String, brand: String = "", group: ItemGroup, color: RGBColor? = nil,
                notes: String = "", added: Date = .now, opened: Date? = nil, paoMonths: Int? = nil,
                bestBefore: Date? = nil, price: Decimal? = nil, uses: Int = 0, hasPhoto: Bool = false,
                catalogID: String? = nil) {
        self.id = id
        self.name = name
        self.brand = brand
        self.group = group
        self.color = color
        self.notes = notes
        self.added = added
        self.opened = opened
        self.paoMonths = paoMonths
        self.bestBefore = bestBefore
        self.price = price
        self.uses = uses
        self.hasPhoto = hasPhoto
        self.catalogID = catalogID
    }

    /// The earlier of the printed date and the end of the period after opening.
    public func expiry(calendar: Calendar = .current) -> Date? {
        let afterOpening = opened.flatMap { opened in
            paoMonths.flatMap { calendar.date(byAdding: .month, value: $0, to: opened) }
        }
        switch (afterOpening, bestBefore) {
        case let (a?, b?): return min(a, b)
        case let (a?, nil): return a
        case let (nil, b?): return b
        default: return nil
        }
    }

    public func freshness(on date: Date = .now, calendar: Calendar = .current) -> Freshness {
        guard let expiry = expiry(calendar: calendar) else { return .unknown }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                           to: calendar.startOfDay(for: expiry)).day ?? 0
        if days < 0 { return .expired(daysAgo: -days) }
        if days <= Freshness.warningDays { return .soon(daysLeft: days) }
        return .fresh(daysLeft: days)
    }

    /// Price divided by uses so far. `nil` until it has a price and has been used.
    public var costPerUse: Decimal? {
        guard let price, uses > 0 else { return nil }
        return price / Decimal(uses)
    }

    public func matches(_ query: String) -> Bool {
        let terms = query.split(whereSeparator: \.isWhitespace)
        guard !terms.isEmpty else { return true }
        let text = [name, brand, notes, group.title, color?.name ?? ""].joined(separator: "\n")
        return terms.allSatisfy { text.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }
}

/// Products to use up first: expired, then soonest to expire (first expired, first out).
public func useFirst(_ items: [VanityItem], on date: Date = .now, calendar: Calendar = .current) -> [VanityItem] {
    items
        .compactMap { item -> (VanityItem, Date)? in
            switch item.freshness(on: date, calendar: calendar) {
            case .soon, .expired: item.expiry(calendar: calendar).map { (item, $0) }
            default: nil
            }
        }
        .sorted { $0.1 < $1.1 }
        .map(\.0)
}

/// Items that go with a color, best kind of harmony first, then closest.
public func matches(for target: RGBColor, in items: [VanityItem]) -> [(harmony: Harmony, items: [VanityItem])] {
    var groups: [Harmony: [(VanityItem, Double)]] = [:]
    for item in items {
        guard let color = item.color, let harmony = Harmony.between(target, and: color) else { continue }
        groups[harmony, default: []].append((item, target.distance(to: color)))
    }
    return Harmony.allCases.compactMap { harmony in
        guard let found = groups[harmony], !found.isEmpty else { return nil }
        return (harmony, found.sorted { $0.1 < $1.1 }.map(\.0))
    }
}
