import SwiftUI

/// Sheet for entering monthly take-home income.
public struct IncomeEditor: View {
    private let currencyCode: String
    private let onSave: (Decimal) -> Void
    @State private var amount: Decimal?
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss

    public init(income: Decimal?, currencyCode: String, onSave: @escaping (Decimal) -> Void) {
        self.currencyCode = currencyCode
        self.onSave = onSave
        _amount = State(initialValue: income)
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Monthly income", value: $amount, format: .currency(code: currencyCode))
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.center)
                        .focused($focused)
                        .listRowBackground(Color.clear)
                } footer: {
                    Text("Your take-home pay for a month, after tax. If it changes from month to month, use a typical month, or a little less to be safe.")
                }
            }
            .navigationTitle("Monthly Income")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", role: .confirm) {
                        guard let amount, amount >= 0 else { return }
                        onSave(amount)
                        dismiss()
                    }
                    .disabled(amount == nil)
                }
                KeyboardDoneButton()
            }
            .task { await focusAfterPresentation { focused = true } }
        }
    }
}
