import SwiftUI
import SeaweedData
import SeaweedModel
import SeaweedUI

/// Income, currency, and what Seaweed does with your data.
public struct SettingsScreen: View {
    @Environment(BudgetStore.self) private var store
    @State private var editingIncome = false

    public init() {}

    public var body: some View {
        @Bindable var store = store
        Form {
            if store.isTemporary {
                Section {
                    Label("Your entries aren't being saved right now. Close Seaweed and open it again.", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }

            Section("Money") {
                Button { editingIncome = true } label: {
                    LabeledContent("Monthly Income") {
                        Text(store.income.map { $0.money(store.currencyCode) } ?? String(localized: "Not set"))
                            .monospacedDigit()
                    }
                    .foregroundStyle(.primary)
                }
                Picker("Currency", selection: $store.currencyCode) {
                    let pinned = Self.pinned(current: store.currencyCode)
                    Section {
                        ForEach(pinned, id: \.self) { code in
                            Text(Self.currencyName(code)).tag(code)
                        }
                    }
                    Section("All Currencies") {
                        ForEach(Self.currencies.filter { !pinned.contains($0) }, id: \.self) { code in
                            Text(Self.currencyName(code)).tag(code)
                        }
                    }
                }
                .pickerStyle(.navigationLink)
            }

            Section {
                Label("Everything stays on this device.", systemImage: "lock.shield")
                Label("No bank logins, no accounts, no servers.", systemImage: "building.columns")
                Label("No ads and no analytics.", systemImage: "eye.slash")
                Link(destination: Self.privacyPolicyURL) {
                    Label("Privacy Policy", systemImage: "hand.raised.fill")
                }
            } header: {
                Text("Privacy")
            } footer: {
                Text("Seaweed only knows what you type in. Deleting the app deletes all of it.")
            }
        }
        .navigationTitle("Settings")
        .sheet(isPresented: $editingIncome) {
            IncomeEditor(income: store.income, currencyCode: store.currencyCode) { store.income = $0 }
        }
    }

    /// The published policy; the same URL is in the App Store listing.
    private static let privacyPolicyURL = URL(string: "https://github.com/developerY/ProBase-iOS/blob/main/docs/seaweed/PrivacyPolicy.md")!

    /// Common currencies sorted by name, with the current one always included.
    private static let currencies: [String] = {
        var codes = Set(Locale.commonISOCurrencyCodes)
        codes.insert(SeaweedSettingsKeys.defaultCurrencyCode)
        return codes.sorted { currencyName($0).localizedCompare(currencyName($1)) == .orderedAscending }
    }()

    /// The chosen currency and this device's currency, shown above the full list.
    private static func pinned(current: String) -> [String] {
        let local = SeaweedSettingsKeys.defaultCurrencyCode
        return current == local ? [current] : [current, local]
    }

    private static func currencyName(_ code: String) -> String {
        let name = Locale.current.localizedString(forCurrencyCode: code) ?? code
        return "\(name) (\(code))"
    }
}

#Preview {
    NavigationStack { SettingsScreen() }
        .environment(BudgetStore.preview())
}
