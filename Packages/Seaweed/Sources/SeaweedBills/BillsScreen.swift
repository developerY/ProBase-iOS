import SwiftUI
import SeaweedData
import SeaweedModel
import SeaweedUI

/// Recurring bills, grouped by category, with their total monthly cost.
public struct BillsScreen: View {
    @Environment(BudgetStore.self) private var store
    @State private var editing: Bill?

    public init() {}

    public var body: some View {
        let code = store.currencyCode
        let monthly = store.bills.reduce(Decimal(0)) { $0 + $1.monthlyAmount }
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Bills each month")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(monthly.money(code))
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .monospacedDigit()
                    Text("Seaweed takes this off your income before showing what's left to spend.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }

            ForEach(BillCategory.allCases) { category in
                let bills = store.bills.filter { $0.category == category }
                if !bills.isEmpty {
                    Section(category.title) {
                        ForEach(bills) { bill in
                            Button { editing = bill } label: {
                                BillRow(bill: bill, currencyCode: code)
                            }
                            .buttonStyle(.plain)
                        }
                        .onDelete { offsets in
                            offsets.map { bills[$0] }.forEach(store.delete)
                        }
                    }
                }
            }

            let missing = Bill.suggestions.filter { suggestion in
                !store.bills.contains { $0.name.localizedCaseInsensitiveCompare(suggestion.name) == .orderedSame }
            }
            if !missing.isEmpty {
                Section {
                    ForEach(missing, id: \.name) { suggestion in
                        Button {
                            editing = Bill(name: suggestion.name, amount: 0, category: suggestion.category)
                        } label: {
                            Label {
                                Text(suggestion.name).foregroundStyle(.primary)
                            } icon: {
                                Image(systemName: "plus.circle.fill").foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                } header: {
                    Text(store.bills.isEmpty ? "Common bills" : "Add more")
                } footer: {
                    Text("Tap a bill you pay to add its amount.")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Bills")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Add Bill", systemImage: "plus") {
                    editing = Bill(name: "", amount: 0, category: .other)
                }
            }
        }
        .sheet(item: $editing) { bill in
            BillEditor(bill: bill, isNew: !store.bills.contains { $0.id == bill.id }, currencyCode: code) {
                store.save($0)
            }
        }
    }
}

private struct BillRow: View {
    let bill: Bill
    let currencyCode: String

    var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(systemImage: bill.category.systemImage, tint: bill.category.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(bill.name)
                Text(bill.frequency.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(bill.amount.money(currencyCode))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                if bill.frequency != .monthly {
                    Text("\(bill.monthlyAmount.money(currencyCode))/mo")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct BillEditor: View {
    let isNew: Bool
    let currencyCode: String
    let onSave: (Bill) -> Void

    @State private var bill: Bill
    @State private var amount: Decimal?
    @FocusState private var focus: Field?
    @Environment(\.dismiss) private var dismiss

    private enum Field { case name, amount }

    init(bill: Bill, isNew: Bool, currencyCode: String, onSave: @escaping (Bill) -> Void) {
        self.isNew = isNew
        self.currencyCode = currencyCode
        self.onSave = onSave
        _bill = State(initialValue: bill)
        _amount = State(initialValue: bill.amount > 0 ? bill.amount : nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    // Labeled rows, so the fields still say what they are once filled in.
                    LabeledContent("Name") {
                        TextField("Rent", text: $bill.name)
                            .multilineTextAlignment(.trailing)
                            .focused($focus, equals: .name)
                    }
                    LabeledContent("Amount") {
                        TextField(Decimal(0).money(currencyCode), value: $amount, format: .currency(code: currencyCode))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .focused($focus, equals: .amount)
                    }
                    Picker("Repeats", selection: $bill.frequency) {
                        ForEach(BillFrequency.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Category", selection: $bill.category) {
                        ForEach(BillCategory.allCases) { category in
                            Label(category.title, systemImage: category.systemImage).tag(category)
                        }
                    }
                } footer: {
                    if let amount, amount > 0, bill.frequency != .monthly {
                        let monthly = Bill(name: "", amount: amount, frequency: bill.frequency, category: .other).monthlyAmount
                        Text("That's about \(monthly.money(currencyCode)) a month.")
                    }
                }
            }
            .navigationTitle(isNew ? "Add Bill" : "Edit Bill")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", role: .confirm) {
                        guard let amount, amount > 0 else { return }
                        bill.amount = amount
                        bill.name = bill.name.trimmingCharacters(in: .whitespaces)
                        onSave(bill)
                        dismiss()
                    }
                    .disabled(!canSave)
                }
                KeyboardDoneButton()
            }
            .task { await focusAfterPresentation { focus = bill.name.isEmpty ? .name : .amount } }
        }
    }

    private var canSave: Bool {
        (amount ?? 0) > 0 && !bill.name.trimmingCharacters(in: .whitespaces).isEmpty
    }
}

#Preview {
    NavigationStack { BillsScreen() }
        .environment(BudgetStore.preview())
}

#Preview("Empty") {
    NavigationStack { BillsScreen() }
        .environment(BudgetStore(inMemory: true))
}
