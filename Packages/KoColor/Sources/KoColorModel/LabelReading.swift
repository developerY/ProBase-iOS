import Foundation

/// What KoColor could read from a product photo. Empty fields weren't found.
public struct ProductDetails: Hashable, Sendable {
    public var name = ""
    public var brand = ""
    public var group: ItemGroup?
    public var shade = ""
    /// Size or volume, such as "30 ml" or "Size M".
    public var size = ""
    /// Fabric for clothing, such as "100% Cotton".
    public var material = ""
    /// Period after opening, in months, from the open-jar symbol.
    public var paoMonths: Int?
    /// The expiry date printed on the package.
    public var bestBefore: Date?

    public init(name: String = "", brand: String = "", group: ItemGroup? = nil, shade: String = "", size: String = "",
                material: String = "", paoMonths: Int? = nil, bestBefore: Date? = nil) {
        self.name = name
        self.brand = brand
        self.group = group
        self.shade = shade
        self.size = size
        self.material = material
        self.paoMonths = paoMonths
        self.bestBefore = bestBefore
    }

    public var isEmpty: Bool { self == ProductDetails() }

    /// Fills in what the person hasn't entered yet. Nothing they typed is replaced.
    ///
    /// - Parameter canChangeGroup: whether the type may change, which is only right while
    ///   it's still the one the editor started with.
    /// - Returns: whether anything changed.
    @discardableResult
    public func fill(_ item: inout VanityItem, canChangeGroup: Bool) -> Bool {
        let before = item
        if item.name.trimmingCharacters(in: .whitespaces).isEmpty, !name.isEmpty { item.name = name }
        if item.brand.trimmingCharacters(in: .whitespaces).isEmpty, !brand.isEmpty { item.brand = brand }
        if canChangeGroup, let group, group != item.group {
            item.group = group
            item.paoMonths = group.isWardrobe ? nil : group.typicalPAOMonths
        }
        // The editor fills in the usual shelf life, so that one may be replaced by the printed one.
        if let paoMonths, !item.group.isWardrobe,
           item.paoMonths == nil || item.paoMonths == item.group.typicalPAOMonths {
            item.paoMonths = paoMonths
        }
        if item.bestBefore == nil, let bestBefore, !item.group.isWardrobe { item.bestBefore = bestBefore }

        var lines: [String] = []
        if !shade.isEmpty { lines.append(String(localized: "Shade: \(shade)")) }
        // "Size M" is shown as "Size: M".
        let size = size.replacing(/^(?i)size[:\s]+/, with: "")
        if !size.isEmpty { lines.append(String(localized: "Size: \(size)")) }
        if !material.isEmpty { lines.append(String(localized: "Material: \(material)")) }
        let notes = item.notes
        let missing = lines.filter { !notes.localizedCaseInsensitiveContains($0) }
        if !missing.isEmpty {
            item.notes = ([notes].filter { !$0.isEmpty } + missing).joined(separator: "\n")
        }
        return item != before
    }

    /// The model's answer, with the facts that rules read reliably from the printed text taking priority.
    public func merged(withRules rules: ProductDetails) -> ProductDetails {
        var merged = self
        merged.paoMonths = rules.paoMonths ?? paoMonths
        merged.bestBefore = rules.bestBefore ?? bestBefore
        if merged.size.isEmpty { merged.size = rules.size }
        return merged
    }
}

/// Reads the details printed on beauty packaging that follow fixed patterns: the open-jar
/// symbol ("12M"), an expiry date ("EXP 03/2027") and the size ("30 ml"). Names and brands
/// need Apple Intelligence.
public enum LabelRules {
    public static func read(_ text: String, calendar: Calendar = .current) -> ProductDetails {
        ProductDetails(size: size(in: text) ?? "", paoMonths: paoMonths(in: text),
                       bestBefore: expiry(in: text, calendar: calendar))
    }

    /// "12M", "12 M" or "use within 12 months". Only common shelf lives count.
    static func paoMonths(in text: String) -> Int? {
        let patterns = [
            #/(?i)\b(\d{1,2})\s?M\b/#,
            #/(?i)\bwithin\s+(\d{1,2})\s+months?\b/#,
        ]
        for pattern in patterns {
            for match in text.matches(of: pattern) {
                if let months = Int(match.output.1), (1...36).contains(months) { return months }
            }
        }
        return nil
    }

    /// The date after "EXP", "Expiry", "Best before" or "Use by": MM/YYYY, MM/YY, YYYY-MM or
    /// YYYY-MM-DD. A month alone means its last day.
    static func expiry(in text: String, calendar: Calendar = .current) -> Date? {
        let label = #/(?i)\b(?:exp(?:iry|ires|\.)?|best\s+before(?:\s+end)?|use\s+by|bbe)\b[\s:.\-]*(?<date>[0-9][0-9/.\-\s]{3,10}[0-9])/#
        guard let match = text.firstMatch(of: label) else { return nil }
        let parts = match.output.date.split(whereSeparator: { "/.- ".contains($0) }).compactMap { Int($0) }

        var year: Int?, month: Int?, day: Int?
        switch parts.count {
        case 2 where parts[0] > 31:                       // 2027-03
            (year, month) = (parts[0], parts[1])
        case 2:                                           // 03/2027 or 03/27
            (month, year) = (parts[0], parts[1] < 100 ? 2000 + parts[1] : parts[1])
        case 3 where parts[0] > 31:                       // 2027-03-15
            (year, month, day) = (parts[0], parts[1], parts[2])
        default:
            return nil
        }
        guard let year, let month, (2000...2100).contains(year), (1...12).contains(month) else { return nil }
        if let day {
            return calendar.date(from: DateComponents(year: year, month: month, day: day))
        }
        // The last day of the month.
        guard let first = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let next = calendar.date(byAdding: .month, value: 1, to: first) else { return nil }
        return calendar.date(byAdding: .day, value: -1, to: next)
    }

    /// "30 ml", "1.7 fl oz", "15g".
    static func size(in text: String) -> String? {
        let pattern = #/(?i)\b(\d+(?:[.,]\d+)?)\s?(ml|g|fl\.?\s?oz|oz)\b/#
        guard let match = text.firstMatch(of: pattern) else { return nil }
        let unit = match.output.2.lowercased().replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: " ", with: "")
        let shown = switch unit {
        case "floz": "fl oz"
        default: unit
        }
        return "\(match.output.1) \(shown)"
    }
}
