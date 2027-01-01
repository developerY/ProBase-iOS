import Foundation
import Testing
@testable import KoColorModel

@Suite struct LabelRulesTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func day(_ date: Date?) -> String? {
        date.map { calendar.dateComponents([.year, .month, .day], from: $0) }
            .map { "\($0.year!)-\($0.month!)-\($0.day!)" }
    }

    @Test func openJarSymbol() {
        #expect(LabelRules.paoMonths(in: "VELVET MATTE\n12M\n3.5 g") == 12)
        #expect(LabelRules.paoMonths(in: "6 M") == 6)
        #expect(LabelRules.paoMonths(in: "Use within 18 months of opening") == 18)
        // Millilitres and sizes aren't shelf lives.
        #expect(LabelRules.paoMonths(in: "30 ml") == nil)
        #expect(LabelRules.paoMonths(in: "Size M") == nil)
        #expect(LabelRules.paoMonths(in: "99M") == nil)
    }

    @Test func expiryDates() {
        #expect(day(LabelRules.expiry(in: "EXP 03/2027", calendar: calendar)) == "2027-3-31")
        #expect(day(LabelRules.expiry(in: "Exp. 02/28", calendar: calendar)) == "2028-2-29")
        #expect(day(LabelRules.expiry(in: "Best before end 2027-11", calendar: calendar)) == "2027-11-30")
        #expect(day(LabelRules.expiry(in: "USE BY: 2027.06.15", calendar: calendar)) == "2027-6-15")
        #expect(LabelRules.expiry(in: "BB CREAM 30 ml", calendar: calendar) == nil)
        #expect(LabelRules.expiry(in: "EXP 13/2027", calendar: calendar) == nil)
        #expect(LabelRules.expiry(in: "Lot 24031", calendar: calendar) == nil)
    }

    @Test func sizes() {
        #expect(LabelRules.size(in: "SERUM 30ml") == "30 ml")
        #expect(LabelRules.size(in: "1.7 FL. OZ") == "1.7 fl oz")
        #expect(LabelRules.size(in: "Net wt 3,5 g") == "3,5 g")
        #expect(LabelRules.size(in: "Shade 220") == nil)
    }

    @Test func readsEverythingTogether() {
        let details = LabelRules.read("GLOW SERUM\n30 ml\n12M\nEXP 09/2027", calendar: calendar)
        #expect(details.paoMonths == 12)
        #expect(details.size == "30 ml")
        #expect(day(details.bestBefore) == "2027-9-30")
        #expect(details.name.isEmpty && details.brand.isEmpty && details.group == nil)
    }
}

@Suite struct ProductDetailsTests {
    @Test func fillsOnlyWhatIsMissing() {
        var item = VanityItem(name: "My Red", group: .face, paoMonths: ItemGroup.face.typicalPAOMonths)
        let details = ProductDetails(name: "Velvet Matte Lipstick", brand: "Kō", group: .lips, shade: "Ruby",
                                     size: "3.5 g", paoMonths: 18)
        #expect(details.fill(&item, canChangeGroup: true))
        #expect(item.name == "My Red")           // typed by the person, kept
        #expect(item.brand == "Kō")
        #expect(item.group == .lips)
        #expect(item.paoMonths == 18)             // printed beats typical
        #expect(item.notes == "Shade: Ruby\nSize: 3.5 g")

        // Reading again adds nothing twice.
        #expect(!details.fill(&item, canChangeGroup: true))
        #expect(item.notes == "Shade: Ruby\nSize: 3.5 g")
    }

    @Test func keepsChosenTypeAndShelfLife() {
        var item = VanityItem(name: "", group: .eyes, paoMonths: 3)
        ProductDetails(group: .lips, paoMonths: 12).fill(&item, canChangeGroup: false)
        #expect(item.group == .eyes)
        #expect(item.paoMonths == 3)              // chosen by the person, not the typical 6
    }

    @Test func clothingGetsNoShelfLife() {
        var item = VanityItem(name: "", group: .face, paoMonths: 12)
        ProductDetails(name: "Linen Shirt", group: .tops, size: "SIZE M", material: "100% Linen", paoMonths: 6).fill(&item, canChangeGroup: true)
        #expect(item.group == .tops)
        #expect(item.paoMonths == nil)
        #expect(item.notes == "Size: M\nMaterial: 100% Linen")
    }

    @Test func rulesWinForPrintedFacts() {
        let model = ProductDetails(name: "Serum", size: "1 oz", paoMonths: 6)
        let rules = ProductDetails(size: "30 ml", paoMonths: 12)
        let merged = model.merged(withRules: rules)
        #expect(merged.name == "Serum")
        #expect(merged.paoMonths == 12)
        #expect(merged.size == "1 oz")            // the model's size is kept when it found one
    }
}
