import Foundation

/// What Seaweed could read from a receipt. Every field is optional: the user checks and
/// completes it in the expense editor before anything is saved.
public struct ReceiptDraft: Sendable, Equatable {
    public enum Source: Sendable, Equatable {
        /// Read by the on-device Apple Intelligence model, checked against the receipt text.
        case appleIntelligence
        /// Read by Seaweed's own rules, used when Apple Intelligence isn't available.
        case rules
    }

    public var merchant: String?
    public var total: Decimal?
    public var date: Date?
    public var category: SpendingCategory?
    public var items: [ReceiptItem]
    public var source: Source

    public init(
        merchant: String? = nil, total: Decimal? = nil, date: Date? = nil,
        category: SpendingCategory? = nil, items: [ReceiptItem] = [], source: Source = .rules
    ) {
        self.merchant = merchant
        self.total = total
        self.date = date
        self.category = category
        self.items = items
        self.source = source
    }

    /// An expense pre-filled from the draft, ready for the user to review.
    public func expense(now: Date = .now) -> Expense {
        let category = category ?? .other
        return Expense(
            amount: total ?? 0,
            category: category,
            note: merchant ?? "",
            date: date.map { min($0, now) } ?? now,
            items: items
        )
    }
}
