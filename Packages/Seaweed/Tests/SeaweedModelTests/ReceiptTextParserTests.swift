import Foundation
import Testing
@testable import SeaweedModel

struct ReceiptTextParserTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 18))!
    }

    private let grocery = """
    TRADER JOE'S
    123 Main Street
    Springfield, IL 62701
    Store #552 (217) 555-0134
    BANANAS              1.29
    OAT MILK             3.49
    SOURDOUGH LOAF       4.99
    FROZEN DUMPLINGS     5.49
    SUBTOTAL            15.26
    TAX                  0.38
    TOTAL               15.64
    VISA                15.64
    CHANGE               0.00
    12/24/2026 5:42 PM
    THANK YOU FOR SHOPPING
    """

    @Test func readsAGroceryReceipt() throws {
        let draft = ReceiptTextParser.parse(grocery, now: now, calendar: calendar)
        #expect(draft.merchant == "Trader Joe's")
        #expect(draft.total == Decimal(string: "15.64"))
        #expect(draft.category == .groceries)
        #expect(draft.source == .rules)
        let date = try #require(draft.date)
        // Data detection reads the time in the device time zone, like the user would.
        #expect(Calendar.current.component(.day, from: date) == 24)
        #expect(draft.items.map(\.name) == ["BANANAS", "OAT MILK", "SOURDOUGH LOAF", "FROZEN DUMPLINGS"])
        #expect(draft.items.first?.price == Decimal(string: "1.29"))
    }

    @Test func totalOnTheNextLineInItsOwnColumn() {
        let text = """
        Blue Door Cafe
        Flat white 4.50
        Croissant 3.75
        Total
        8.25
        """
        let draft = ReceiptTextParser.parse(text, now: now, calendar: calendar)
        #expect(draft.total == Decimal(string: "8.25"))
        #expect(draft.category == .dining)
    }

    @Test func ignoresSavingsAndUsesTheLargestTotal() {
        let text = """
        MARKET
        TOTAL SAVINGS 3.00
        TOTAL 42.10
        """
        #expect(ReceiptTextParser.parse(text, now: now, calendar: calendar).total == Decimal(string: "42.10"))
    }

    @Test func withoutATotalLineTakesTheLargestAmountButNotCash() {
        let text = """
        Corner Shop
        Batteries 6.99
        Tape 2.50
        Cash 20.00
        """
        #expect(ReceiptTextParser.parse(text, now: now, calendar: calendar).total == Decimal(string: "6.99"))
    }

    @Test(arguments: [
        ("TOTAL 1,234.56", "1234.56"),
        ("Summe 12,99", "12.99"),
        ("TOTAL $ 7.00", "7.00"),
        ("Gesamt 1.234,50", "1234.50"),
    ])
    func readsAmountFormats(line: String, expected: String) {
        #expect(ReceiptTextParser.amounts(in: line).last == Decimal(string: expected))
    }

    @Test func wholeNumbersAndPhoneNumbersArentMoney() {
        #expect(ReceiptTextParser.amounts(in: "Store #552 (217) 555-0134").isEmpty)
        #expect(ReceiptTextParser.amounts(in: "Qty 3").isEmpty)
    }

    @Test func ignoresDatesInTheFuture() {
        let text = """
        Shoe Store
        Sneakers 89.00
        TOTAL 89.00
        Return by 01/30/2027
        """
        #expect(ReceiptTextParser.parse(text, now: now, calendar: calendar).date == nil)
    }

    @Test func draftBecomesAnExpenseForReview() {
        let draft = ReceiptDraft(merchant: "Blue Door Cafe", total: 8, date: nil, category: .dining,
                                 items: [ReceiptItem(name: "Flat white", price: 4)])
        let expense = draft.expense(now: now)
        #expect(expense.amount == 8)
        #expect(expense.note == "Blue Door Cafe")
        #expect(expense.kind == .want)
        #expect(expense.date == now)
        #expect(expense.items.count == 1)
    }
}
