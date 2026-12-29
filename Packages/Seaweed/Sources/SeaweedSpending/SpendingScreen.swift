import SwiftUI
import SeaweedData
import SeaweedModel
import SeaweedScan
import SeaweedUI

/// Every expense, grouped by day with a daily total. Swipe to delete, tap to edit.
public struct SpendingScreen: View {
    @Environment(BudgetStore.self) private var store
    @State private var editing: Expense?
    @State private var adding = false
    @State private var receiptSource: ReceiptSource?

    public init() {}

    public var body: some View {
        let code = store.currencyCode
        Group {
            if store.expenses.isEmpty {
                ContentUnavailableView {
                    Label("No Spending Yet", systemImage: "cart")
                } description: {
                    Text("Day-to-day purchases you add appear here. Bills are kept separately.")
                } actions: {
                    Button("Add Expense") { adding = true }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                List {
                    ForEach(days, id: \.day) { group in
                        Section {
                            ForEach(group.expenses) { expense in
                                Button { editing = expense } label: {
                                    ExpenseRow(expense: expense, currencyCode: code)
                                }
                                .buttonStyle(.plain)
                            }
                            .onDelete { offsets in
                                offsets.map { group.expenses[$0] }.forEach(store.delete)
                            }
                        } header: {
                            HStack {
                                Text(group.day, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                                Spacer()
                                Text(group.total.money(code)).monospacedDigit()
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Spending")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("Add", systemImage: "plus") {
                    Button("Add Expense", systemImage: "square.and.pencil") { adding = true }
                    Button("Scan Receipt", systemImage: "doc.text.viewfinder") { receiptSource = .camera }
                    Button("Choose Receipt Photo", systemImage: "photo") { receiptSource = .photoLibrary }
                }
            }
        }
        .receiptScanner(source: $receiptSource, currencyCode: code) { store.save($0) }
        .sheet(isPresented: $adding) {
            ExpenseEditor(currencyCode: code) { store.save($0) }
        }
        .sheet(item: $editing) { expense in
            ExpenseEditor(expense: expense, currencyCode: code) { store.save($0) }
        }
    }

    /// Expenses grouped by calendar day, newest day first.
    private var days: [(day: Date, expenses: [Expense], total: Decimal)] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: store.expenses) { calendar.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { day in
            let expenses = grouped[day, default: []].sorted { $0.date > $1.date }
            return (day, expenses, expenses.reduce(0) { $0 + $1.amount })
        }
    }
}

#Preview {
    NavigationStack { SpendingScreen() }
        .environment(BudgetStore.preview())
}
