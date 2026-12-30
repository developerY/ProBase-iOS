import Foundation
import Testing
@testable import KoColorModel

@Suite struct ColorScienceTests {
    @Test func hexRoundTrip() throws {
        let color = try #require(RGBColor(hex: "#a21caf"))
        #expect(color.hex == "#A21CAF")
        #expect(RGBColor(hex: "fff")?.hex == "#FFFFFF")
        #expect(RGBColor(hex: "#12345") == nil)
        #expect(RGBColor(hex: "zzzzzz") == nil)
    }

    @Test func hslOfPrimaries() {
        let red = RGBColor(red: 1, green: 0, blue: 0).hsl
        #expect(red.hue == 0 && red.saturation == 1 && red.lightness == 0.5)
        #expect(RGBColor(red: 0, green: 1, blue: 0).hsl.hue == 120)
        #expect(RGBColor(red: 0, green: 0, blue: 1).hsl.hue == 240)
        #expect(RGBColor(red: 0.5, green: 0.5, blue: 0.5).hsl.saturation == 0)
    }

    @Test func distanceIsPerceptual() {
        let red = RGBColor(hex: "#C8102E")!
        #expect(red.distance(to: red) == 0)
        #expect(red.distance(to: RGBColor(hex: "#C5132F")!) < 3)
        #expect(red.distance(to: RGBColor(hex: "#2F6DB5")!) > 50)
    }

    @Test func neutralsAndTemperature() {
        #expect(RGBColor(hex: "#111111")!.isNeutral)
        #expect(RGBColor(hex: "#F8F8F6")!.isNeutral)
        #expect(RGBColor(hex: "#8E8E8E")!.temperature == .neutral)
        #expect(RGBColor(hex: "#E8772E")!.temperature == .warm)
        #expect(RGBColor(hex: "#2F6DB5")!.temperature == .cool)
        #expect(!RGBColor(hex: "#C2187F")!.isNeutral)
        // Fashion neutrals: navy, camel, beige. Bright and mid colors are not.
        #expect(RGBColor(hex: "#011D57")!.isNeutral)
        #expect(RGBColor(hex: "#B98A55")!.isNeutral)
        #expect(RGBColor(hex: "#D9C3A0")!.isNeutral)
        #expect(!RGBColor(hex: "#A50F2D")!.isNeutral)
        #expect(!RGBColor(hex: "#1F7A7A")!.isNeutral)
    }

    @Test func names() {
        #expect(RGBColor(hex: "#1E2943")!.name == "Navy")
        #expect(RGBColor(hex: "#C9102C")!.name == "Red")
        #expect(RGBColor(hex: "#000000")!.name == "Black")
        #expect(["Bright Blue", "Royal Blue", "Blue", "Cobalt"].contains(RGBColor(hex: "#0161FD")!.name))
        #expect(RGBColor(hex: "#282818")!.name == "Dark Olive")
    }

    @Test func harmonyRules() {
        let red = RGBColor(hex: "#C8102E")!
        #expect(Harmony.between(red, and: RGBColor(hex: "#C5132F")!) == .match)
        #expect(Harmony.between(red, and: RGBColor(hex: "#E8772E")!) == .analogous)
        #expect(Harmony.between(red, and: RGBColor(hex: "#1F7A7A")!) == .complementary)
        #expect(Harmony.between(red, and: RGBColor(hex: "#111111")!) == .neutral)
        // Red and a mid green-yellow are neither close nor opposite.
        #expect(Harmony.between(red, and: RGBColor(hex: "#7FBF2A")!) == nil)
        // A neutral target goes with any color.
        let gray = RGBColor(hex: "#8E8E8E")!
        #expect(Harmony.between(gray, and: RGBColor(hex: "#2F6DB5")!) == .anyColor)
        #expect(Harmony.between(gray, and: RGBColor(hex: "#F8F8F6")!) == .neutral)
    }

    @Test func dominantColorsFindTheBigAreasFirst() {
        let red = RGBColor(hex: "#C8102E")!, blue = RGBColor(hex: "#2F6DB5")!, nearRed = RGBColor(hex: "#C5132F")!
        let pixels = Array(repeating: red, count: 600) + Array(repeating: nearRed, count: 100) + Array(repeating: blue, count: 300)
        let colors = DominantColors.extract(from: pixels, count: 5)
        #expect(colors.count == 2)
        #expect(colors[0].distance(to: red) < 3)
        #expect(colors[1].distance(to: blue) < 3)
        #expect(DominantColors.extract(from: []).isEmpty)
    }
}

@Suite struct VanityItemTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    @Test func expiryIsTheEarlierOfOpeningAndPackageDates() {
        var item = VanityItem(name: "Mascara", group: .eyes, opened: date(2026, 6, 1), paoMonths: 6)
        #expect(item.expiry(calendar: calendar) == date(2026, 12, 1))
        item.bestBefore = date(2026, 10, 1)
        #expect(item.expiry(calendar: calendar) == date(2026, 10, 1))
        item.opened = nil
        #expect(item.expiry(calendar: calendar) == date(2026, 10, 1))
        item.bestBefore = nil
        #expect(item.expiry(calendar: calendar) == nil)
    }

    @Test func freshnessStates() {
        let item = VanityItem(name: "Lipstick", group: .lips, opened: date(2026, 1, 15), paoMonths: 12)
        #expect(item.freshness(on: date(2026, 6, 1), calendar: calendar) == .fresh(daysLeft: 228))
        #expect(item.freshness(on: date(2027, 1, 5), calendar: calendar) == .soon(daysLeft: 10))
        #expect(item.freshness(on: date(2027, 1, 18), calendar: calendar) == .expired(daysAgo: 3))
        #expect(VanityItem(name: "Dress", group: .dresses).freshness() == .unknown)
    }

    @Test func useFirstOrdersByExpiry() {
        let now = date(2026, 12, 29)
        let items = [
            VanityItem(name: "soon", group: .lips, bestBefore: date(2027, 1, 20)),
            VanityItem(name: "expired", group: .eyes, bestBefore: date(2026, 12, 1)),
            VanityItem(name: "fresh", group: .face, bestBefore: date(2027, 6, 1)),
            VanityItem(name: "unknown", group: .face),
        ]
        #expect(useFirst(items, on: now, calendar: calendar).map(\.name) == ["expired", "soon"])
    }

    @Test func costPerUse() {
        var item = VanityItem(name: "Blazer", group: .outerwear, price: 140)
        #expect(item.costPerUse == nil)
        item.uses = 20
        #expect(item.costPerUse == 7)
    }

    @Test func matchesGroupsByHarmonyClosestFirst() {
        let red = RGBColor(hex: "#C8102E")!
        let items = [
            VanityItem(name: "Orange scarf", group: .accessories, color: RGBColor(hex: "#E8772E")),
            VanityItem(name: "Black boots", group: .shoes, color: RGBColor(hex: "#111111")),
            VanityItem(name: "Red lipstick", group: .lips, color: RGBColor(hex: "#C5132F")),
            VanityItem(name: "Lime top", group: .tops, color: RGBColor(hex: "#7FBF2A")),
            VanityItem(name: "Serum", group: .skincare),
        ]
        let found = matches(for: red, in: items)
        #expect(found.map(\.harmony) == [.match, .analogous, .neutral])
        #expect(found.first?.items.map(\.name) == ["Red lipstick"])
    }

    @Test func searchIncludesColorName() {
        let item = VanityItem(name: "Wrap dress", brand: "Atelier", group: .dresses, color: RGBColor(hex: "#1E2943"))
        #expect(item.matches("navy"))
        #expect(item.matches("atelier dress"))
        #expect(!item.matches("red"))
    }
}
