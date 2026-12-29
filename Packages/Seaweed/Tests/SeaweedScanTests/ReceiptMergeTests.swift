import Foundation
import Testing
@testable import SeaweedModel
@testable import SeaweedScan

/// The model's answer is only trusted where the printed receipt agrees with it.
@MainActor
struct ReceiptMergeTests {
    private let text = """
    GREEN LEAF MARKET
    12/26/2026 10:14 AM
    Organic Bananas   2.19
    Baby Spinach   3.49
    TOTAL   5.68
    """

    private let now = Date(timeIntervalSince1970: 1_798_500_000) // Dec 2026

    private func fields(total: Double, date: String = "2026-12-26", items: [ReceiptLine]) -> ReceiptFields {
        ReceiptFields(merchantName: "GREEN LEAF MARKET", totalPaid: total, purchaseDate: date, category: .groceries, lineItems: items)
    }

    private var rules: ReceiptDraft { ReceiptTextParser.parse(text, now: now) }

    @Test func acceptsATotalThatIsPrinted() {
        let draft = ReceiptReader.merge(fields(total: 5.68, items: []), with: rules, text: text, now: now)
        #expect(draft.total == Decimal(string: "5.68"))
        #expect(draft.source == .appleIntelligence)
        #expect(draft.merchant == "Green Leaf Market")
        #expect(draft.category == .groceries)
    }

    @Test func rejectsAMadeUpTotal() {
        let draft = ReceiptReader.merge(fields(total: 56.80, items: []), with: rules, text: text, now: now)
        #expect(draft.total == Decimal(string: "5.68"))
    }

    @Test func dropsItemsWhosePriceIsntOnTheReceipt() {
        let items = [ReceiptLine(name: "Organic Bananas", price: 2.19), ReceiptLine(name: "Avocado", price: 1.99)]
        let draft = ReceiptReader.merge(fields(total: 5.68, items: items), with: rules, text: text, now: now)
        #expect(draft.items.map(\.name) == ["Organic Bananas"])
    }

    @Test func keepsThePrintedTimeWhenTheDayAgrees() throws {
        let draft = ReceiptReader.merge(fields(total: 5.68, items: []), with: rules, text: text, now: now)
        let date = try #require(draft.date)
        #expect(Calendar.current.component(.hour, from: date) == 10)
        #expect(Calendar.current.component(.minute, from: date) == 14)
    }

    @Test func ignoresAFutureDate() throws {
        let draft = ReceiptReader.merge(fields(total: 5.68, date: "2030-01-01", items: []), with: rules, text: text, now: now)
        let date = try #require(draft.date)
        #expect(Calendar.current.component(.day, from: date) == 26)
    }
}
