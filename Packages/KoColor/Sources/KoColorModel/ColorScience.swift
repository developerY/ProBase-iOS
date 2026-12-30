import Foundation

/// An sRGB color with components from 0 to 1.
public struct RGBColor: Hashable, Codable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
    }

    /// Parses "#A21CAF", "A21CAF" or "#a2c".
    public init?(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("#") { text.removeFirst() }
        if text.count == 3 { text = text.map { "\($0)\($0)" }.joined() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return nil }
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }

    /// "#A21CAF".
    public var hex: String {
        let r = Int((red * 255).rounded()), g = Int((green * 255).rounded()), b = Int((blue * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    // MARK: HSL

    /// Hue in degrees 0..<360, saturation and lightness 0...1.
    public var hsl: (hue: Double, saturation: Double, lightness: Double) {
        let maxValue = max(red, green, blue), minValue = min(red, green, blue)
        let lightness = (maxValue + minValue) / 2
        let delta = maxValue - minValue
        guard delta > 0.0001 else { return (0, 0, lightness) }
        let saturation = delta / (1 - abs(2 * lightness - 1))
        var hue: Double
        switch maxValue {
        case red: hue = ((green - blue) / delta).truncatingRemainder(dividingBy: 6)
        case green: hue = (blue - red) / delta + 2
        default: hue = (red - green) / delta + 4
        }
        hue *= 60
        if hue < 0 { hue += 360 }
        return (hue, min(saturation, 1), lightness)
    }

    // MARK: CIE Lab

    /// CIE L*a*b* (D65), for measuring how different two colors look.
    public var lab: (l: Double, a: Double, b: Double) {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let r = linear(red), g = linear(green), b = linear(blue)
        let x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
        let y = 0.2126 * r + 0.7152 * g + 0.0722 * b
        let z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
        func f(_ t: Double) -> Double { t > 0.008856 ? cbrt(t) : 7.787 * t + 16.0 / 116.0 }
        let fx = f(x), fy = f(y), fz = f(z)
        return (116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))
    }

    /// Perceived difference (CIE76 ΔE). Under about 2.3 is hard to see; over 25 is clearly different.
    public func distance(to other: RGBColor) -> Double {
        let a = lab, b = other.lab
        return sqrt(pow(a.l - b.l, 2) + pow(a.a - b.a, 2) + pow(a.b - b.b, 2))
    }

    /// Perceived difference (CIE94 ΔE), which forgives saturation more than hue. Better for naming.
    public func distance94(to other: RGBColor) -> Double {
        let a = lab, b = other.lab
        let c1 = sqrt(a.a * a.a + a.b * a.b), c2 = sqrt(b.a * b.a + b.b * b.b)
        let dL = a.l - b.l, dC = c1 - c2
        let dA = a.a - b.a, dB = a.b - b.b
        let dH = sqrt(max(0, dA * dA + dB * dB - dC * dC))
        let sC = 1 + 0.045 * c1, sH = 1 + 0.015 * c1
        return sqrt(dL * dL + pow(dC / sC, 2) + pow(dH / sH, 2))
    }

    /// Colorfulness (CIE LCh chroma).
    var chroma: Double { let lab = lab; return sqrt(lab.a * lab.a + lab.b * lab.b) }

    /// Hue angle in Lab, in degrees 0..<360.
    var labHue: Double {
        let lab = lab
        let angle = atan2(lab.b, lab.a) * 180 / .pi
        return angle < 0 ? angle + 360 : angle
    }

    /// Colors that go with almost anything: black, white and grays; very dark shades such as
    /// navy, chocolate and charcoal; and soft earth tones such as beige, camel and tan.
    public var isNeutral: Bool {
        let lab = lab, chroma = chroma
        if chroma < 14 || lab.l < 12 || lab.l > 95 { return true }
        if lab.l < 25 && chroma < 50 { return true }
        if (50...115).contains(labHue) && chroma < 40 && (30...92).contains(lab.l) { return true }
        return false
    }

    /// Warm, cool or neutral, from the hue.
    public var temperature: ColorTemperature {
        if isNeutral { return .neutral }
        let hue = hsl.hue
        // Reds, oranges and yellows read warm; greens through blues and violets read cool.
        if hue < 75 || hue >= 330 { return .warm }
        if hue >= 150 && hue < 300 { return .cool }
        return .neutral
    }

    /// White or black, whichever is easier to read on this color.
    public var prefersDarkText: Bool { lab.l > 62 }

    /// The closest name from a short, everyday list.
    public var name: String {
        ColorName.all.min { distance94(to: $0.color) < distance94(to: $1.color) }?.name ?? hex
    }
}

public enum ColorTemperature: String, Sendable {
    case warm, cool, neutral

    public var title: String {
        switch self {
        case .warm: String(localized: "Warm")
        case .cool: String(localized: "Cool")
        case .neutral: String(localized: "Neutral")
        }
    }
}

/// Everyday color names for describing a swatch.
enum ColorName {
    static let all: [(name: String, color: RGBColor)] = [
        ("Black", "#111111"), ("Charcoal", "#36454F"), ("Gray", "#8E8E8E"), ("Silver", "#C0C0C0"), ("White", "#F8F8F6"),
        ("Ivory", "#F3EBD8"), ("Beige", "#D9C3A0"), ("Camel", "#B98A55"), ("Tan", "#C9A27E"), ("Brown", "#6B4226"),
        ("Chocolate", "#3D2314"), ("Burgundy", "#7A1730"), ("Wine", "#5E1224"), ("Red", "#C8102E"), ("Crimson", "#A50F2D"),
        ("Coral", "#F27059"), ("Peach", "#F6B88E"), ("Nude", "#D8A48F"), ("Rose", "#D9738B"), ("Pink", "#F4A6C1"),
        ("Fuchsia", "#C2187F"), ("Berry", "#8E2A5C"), ("Plum", "#5E2A57"), ("Lavender", "#B9A6D9"), ("Purple", "#6A3D9A"),
        ("Navy", "#1F2A44"), ("Navy", "#0A1F5C"), ("Blue", "#2F6DB5"), ("Royal Blue", "#2250D9"), ("Bright Blue", "#0A6CFF"),
        ("Cobalt", "#0047AB"), ("Sky Blue", "#8CC5E8"), ("Teal", "#1F7A7A"), ("Turquoise", "#3CC7C0"),
        ("Magenta", "#E0109A"), ("Violet", "#7F3FE0"), ("Lime", "#9ACD32"), ("Bright Green", "#2DBE4E"),
        ("Scarlet", "#F02A12"), ("Dark Olive", "#33331F"), ("Khaki", "#B5A77A"), ("Lilac", "#C8A2C8"),
        ("Mint", "#A8E6CF"), ("Sage", "#9CAF88"), ("Olive", "#6B7033"), ("Green", "#2E8B57"), ("Emerald", "#0F7A4D"),
        ("Forest", "#234D32"), ("Mustard", "#D4A017"), ("Yellow", "#F5D547"), ("Gold", "#C9A227"), ("Orange", "#E8772E"),
        ("Rust", "#A9472A"), ("Terracotta", "#C46A4A"),
    ].map { (String(localized: String.LocalizationValue($0.0)), RGBColor(hex: $0.1)!) }
}

/// How an item's color relates to a chosen color.
public enum Harmony: Int, CaseIterable, Comparable, Sendable {
    /// Nearly the same color.
    case match
    /// Neighbors on the color wheel.
    case analogous
    /// Opposites that make each other stand out.
    case complementary
    /// A neutral that goes with anything.
    case neutral
    /// Any color, because the chosen color is itself a neutral.
    case anyColor

    public static func < (lhs: Harmony, rhs: Harmony) -> Bool { lhs.rawValue < rhs.rawValue }

    public var title: String {
        switch self {
        case .match: String(localized: "Same Shade")
        case .analogous: String(localized: "Neighbors")
        case .complementary: String(localized: "Contrast")
        case .neutral: String(localized: "Neutrals")
        case .anyColor: String(localized: "Any Color")
        }
    }

    public var detail: String {
        switch self {
        case .match: String(localized: "Close to the same color, for a tonal look.")
        case .analogous: String(localized: "Next to it on the color wheel, for an easy blend.")
        case .complementary: String(localized: "Across the color wheel, so both colors pop.")
        case .neutral: String(localized: "Quiet colors that go with almost anything.")
        case .anyColor: String(localized: "This is a neutral, so it works with every color.")
        }
    }

    public var systemImage: String {
        switch self {
        case .match: "equal.circle.fill"
        case .analogous: "circle.lefthalf.filled"
        case .complementary: "circle.righthalf.filled.inverse"
        case .neutral: "circle.dotted.circle"
        case .anyColor: "paintpalette.fill"
        }
    }

    /// How `color` relates to `target`, or `nil` if they don't go together by these rules.
    public static func between(_ target: RGBColor, and color: RGBColor) -> Harmony? {
        if target.distance(to: color) < 14 { return .match }
        if color.isNeutral { return .neutral }
        if target.isNeutral { return .anyColor }
        let difference = abs(target.hsl.hue - color.hsl.hue)
        let angle = min(difference, 360 - difference)
        if angle <= 40 { return .analogous }
        if abs(angle - 180) <= 30 { return .complementary }
        return nil
    }
}

/// Finds the few colors that make up most of an image.
public enum DominantColors {
    /// - Parameters:
    ///   - pixels: Pixels from a small thumbnail; a few thousand is plenty.
    ///   - count: How many colors to return, most common first.
    public static func extract(from pixels: [RGBColor], count: Int = 5) -> [RGBColor] {
        guard !pixels.isEmpty else { return [] }
        // Bucket into 16 levels per channel and average each bucket.
        var buckets: [Int: (sum: (Double, Double, Double), count: Int)] = [:]
        for pixel in pixels {
            let key = Int(pixel.red * 15.99) << 8 | Int(pixel.green * 15.99) << 4 | Int(pixel.blue * 15.99)
            let old = buckets[key] ?? ((0, 0, 0), 0)
            buckets[key] = ((old.sum.0 + pixel.red, old.sum.1 + pixel.green, old.sum.2 + pixel.blue), old.count + 1)
        }
        let ranked = buckets.values
            .map { (color: RGBColor(red: $0.sum.0 / Double($0.count), green: $0.sum.1 / Double($0.count), blue: $0.sum.2 / Double($0.count)),
                    count: $0.count) }
            .sorted { $0.count > $1.count }

        // Merge buckets that look alike, so the result isn't five shades of one color.
        var merged: [(color: RGBColor, count: Int)] = []
        for candidate in ranked {
            if let index = merged.firstIndex(where: { $0.color.distance(to: candidate.color) < 18 }) {
                merged[index].count += candidate.count
            } else {
                merged.append(candidate)
            }
        }
        return merged.sorted { $0.count > $1.count }.prefix(count).map(\.color)
    }
}
