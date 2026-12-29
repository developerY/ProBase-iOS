import SwiftUI
import SeaweedModel

/// One expense in a list: category icon, note or category name, time, and amount.
public struct ExpenseRow: View {
    private let expense: Expense
    private let currencyCode: String
    private let showsDay: Bool

    public init(expense: Expense, currencyCode: String, showsDay: Bool = false) {
        self.expense = expense
        self.currencyCode = currencyCode
        self.showsDay = showsDay
    }

    public var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(systemImage: expense.category.systemImage, tint: expense.category.tint)
            VStack(alignment: .leading, spacing: 2) {
                if expense.note.isEmpty {
                    Text(expense.category.title).font(.body)
                } else {
                    Text(expense.note).font(.body).lineLimit(1)
                }
                HStack(spacing: 4) {
                    Text(expense.date, format: showsDay ? .dateTime.month(.abbreviated).day() : .dateTime.hour().minute())
                    Text("·")
                    Text(expense.kind.title)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Text(expense.amount.money(currencyCode))
                .font(.body.weight(.semibold))
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
