import SwiftUI
import SeaweedModel

/// How a pre-filled expense was read from a receipt, shown as a banner in the editor.
public struct ScanSummary {
    public var image: UIImage?
    public var usedAppleIntelligence: Bool

    public init(image: UIImage?, usedAppleIntelligence: Bool) {
        self.image = image
        self.usedAppleIntelligence = usedAppleIntelligence
    }
}

/// Sheet for adding or editing a day-to-day expense.
/// The amount field is focused straight away so logging a purchase takes a few seconds.
public struct ExpenseEditor: View {
    private let isNew: Bool
    private let scan: ScanSummary?
    private let currencyCode: String
    private let onSave: (Expense) -> Void

    @State private var expense: Expense
    @State private var amount: Decimal?
    @FocusState private var amountFocused: Bool
    @Environment(\.dismiss) private var dismiss

    /// - Parameter expense: The expense to edit, or `nil` to add a new one.
    public init(expense: Expense? = nil, currencyCode: String, onSave: @escaping (Expense) -> Void) {
        isNew = expense == nil
        scan = nil
        self.currencyCode = currencyCode
        self.onSave = onSave
        let initial = expense ?? Expense(amount: 0, category: .groceries)
        _expense = State(initialValue: initial)
        _amount = State(initialValue: expense?.amount)
    }

    /// A new expense pre-filled from a scanned receipt, for the user to check and save.
    public init(prefilled expense: Expense, scan: ScanSummary, currencyCode: String, onSave: @escaping (Expense) -> Void) {
        isNew = true
        self.scan = scan
        self.currencyCode = currencyCode
        self.onSave = onSave
        _expense = State(initialValue: expense)
        _amount = State(initialValue: expense.amount > 0 ? expense.amount : nil)
    }

    public var body: some View {
        NavigationStack {
            Form {
                if let scan {
                    ScanBanner(scan: scan, foundTotal: amount != nil)
                }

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

                if !expense.items.isEmpty {
                    Section {
                        ForEach(expense.items.indices, id: \.self) { index in
                            let item = expense.items[index]
                            LabeledContent(item.name) {
                                if let price = item.price {
                                    Text(price.money(currencyCode)).monospacedDigit()
                                }
                            }
                        }
                        .onDelete { expense.items.remove(atOffsets: $0) }
                    } header: {
                        Text("^[\(expense.items.count) item](inflect: true)")
                    } footer: {
                        Text("Swipe to remove anything that isn't an item. Items are saved with the expense.")
                    }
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
            .task { if isNew && scan == nil { await focusAfterPresentation { amountFocused = true } } }
        }
    }
}

/// "Filled in from your receipt": the photo and how it was read.
private struct ScanBanner: View {
    let scan: ScanSummary
    let foundTotal: Bool

    var body: some View {
        Section {
            HStack(spacing: 12) {
                if let image = scan.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 52, height: 68)
                        .clipShape(.rect(cornerRadius: 8))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Label(foundTotal ? "Filled in from your receipt" : "Couldn't find the total",
                          systemImage: scan.usedAppleIntelligence ? "apple.intelligence" : "doc.text.viewfinder")
                        .font(.subheadline.weight(.semibold))
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var detail: LocalizedStringKey {
        if !foundTotal {
            return "Type the amount paid. Anything else Seaweed found is filled in below."
        }
        return scan.usedAppleIntelligence
            ? "Read on this device with Apple Intelligence. Check the details before saving."
            : "Read on this device. Check the details before saving."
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
