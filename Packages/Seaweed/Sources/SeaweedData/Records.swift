import Foundation
import SwiftData
import SeaweedModel

/// SwiftData row for a `Bill`. Enums are stored as raw strings so new cases don't break old data.
@Model
final class BillRecord {
    @Attribute(.unique) var id: UUID
    var name: String
    var amount: Decimal
    var frequency: String
    var category: String
    var createdAt: Date

    init(_ bill: Bill) {
        id = bill.id
        name = bill.name
        amount = bill.amount
        frequency = bill.frequency.rawValue
        category = bill.category.rawValue
        createdAt = .now
    }

    func update(from bill: Bill) {
        name = bill.name
        amount = bill.amount
        frequency = bill.frequency.rawValue
        category = bill.category.rawValue
    }

    var bill: Bill {
        Bill(
            id: id, name: name, amount: amount,
            frequency: BillFrequency(rawValue: frequency) ?? .monthly,
            category: BillCategory(rawValue: category) ?? .other
        )
    }
}

/// SwiftData row for an `Expense`.
@Model
final class ExpenseRecord {
    @Attribute(.unique) var id: UUID
    var amount: Decimal
    var category: String
    var kind: String
    var note: String
    var date: Date
    /// Receipt line items as JSON. Optional so stores from before scanning migrate automatically.
    var itemsData: Data?

    init(_ expense: Expense) {
        id = expense.id
        amount = expense.amount
        category = expense.category.rawValue
        kind = expense.kind.rawValue
        note = expense.note
        date = expense.date
        itemsData = Self.encode(expense.items)
    }

    func update(from expense: Expense) {
        amount = expense.amount
        category = expense.category.rawValue
        kind = expense.kind.rawValue
        note = expense.note
        date = expense.date
        itemsData = Self.encode(expense.items)
    }

    private static func encode(_ items: [ReceiptItem]) -> Data? {
        items.isEmpty ? nil : try? JSONEncoder().encode(items)
    }

    var expense: Expense {
        let category = SpendingCategory(rawValue: category) ?? .other
        return Expense(
            id: id, amount: amount, category: category,
            kind: SpendingKind(rawValue: kind) ?? category.defaultKind,
            note: note, date: date,
            items: itemsData.flatMap { try? JSONDecoder().decode([ReceiptItem].self, from: $0) } ?? []
        )
    }
}
