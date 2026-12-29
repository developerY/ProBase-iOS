import SwiftUI
import SeaweedModel

/// Sheet for adding or editing a day-to-day expense.
/// The amount field is focused straight away so logging a purchase takes a few seconds.
public struct ExpenseEditor: View {
    private let isNew: Bool
    private let currencyCode: String
    private let onSave: (Expense) -> Void

    @State private var expense: Expense
    @State private var amount: Decimal?
    @FocusState private var amountFocused: Bool
    @Environment(\.dismiss) private var dismiss

    /// - Parameter expense: The expense to edit, or `nil` to add a new one.
    public init(expense: Expense? = nil, currencyCode: String, onSave: @escaping (Expense) -> Void) {
        isNew = expense == nil
        self.currencyCode = currencyCode
        self.onSave = onSave
        let initial = expense ?? Expense(amount: 0, category: .groceries)
        _expense = State(initialValue: initial)
        _amount = State(initialValue: expense?.amount)
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Amount", value: $amount, format: .currency(code: currencyCode))
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.center)
                        .focused($amountFocused)
                        .listRowBackground(Color.clear)
                }

                // Type and note come before the category grid so the keypad doesn't hide them.
                Section {
                    Picker("Type", selection: $expense.kind) {
                        ForEach(SpendingKind.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField("Note", text: $expense.note)
                } footer: {
                    Text("Needs are essentials, like groceries. Wants are nice to have. Seaweed shows the split so you can see where money goes.")
                }

                Section("Category") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 8)], spacing: 8) {
                        ForEach(SpendingCategory.allCases) { category in
                            CategoryChip(category: category, selected: expense.category == category) {
                                expense.category = category
                                expense.kind = category.defaultKind
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    DatePicker("Date", selection: $expense.date, in: ...Date.now, displayedComponents: [.date, .hourAndMinute])
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isNew ? "Add Expense" : "Edit Expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", role: .confirm) {
                        guard let amount, amount > 0 else { return }
                        expense.amount = amount
                        onSave(expense)
                        dismiss()
                    }
                    .disabled((amount ?? 0) <= 0)
                }
                KeyboardDoneButton()
            }
            .task { if isNew { await focusAfterPresentation { amountFocused = true } } }
        }
    }
}

private struct CategoryChip: View {
    let category: SpendingCategory
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                CategoryIcon(systemImage: category.systemImage, tint: category.tint, size: 32)
                Text(category.title)
                    .font(.caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(selected ? Color.accentColor.opacity(0.15) : .clear, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

#Preview {
    ExpenseEditor(currencyCode: "USD") { _ in }
}
