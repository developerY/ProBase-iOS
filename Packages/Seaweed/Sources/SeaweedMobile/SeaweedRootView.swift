import SwiftUI
import SeaweedBills
import SeaweedData
import SeaweedHome
import SeaweedSettings
import SeaweedSpending

/// The app's tabs. Owns the single `BudgetStore` and shares it through the environment.
public struct SeaweedRootView: View {
    @State private var store: BudgetStore

    public init() {
        _store = State(initialValue: BudgetStore())
    }

    init(store: BudgetStore) {
        _store = State(initialValue: store)
    }

    public var body: some View {
        TabView {
            Tab("Home", systemImage: "leaf.fill") {
                NavigationStack { HomeScreen() }
            }
            Tab("Spending", systemImage: "cart.fill") {
                NavigationStack { SpendingScreen() }
            }
            Tab("Bills", systemImage: "calendar.badge.clock") {
                NavigationStack { BillsScreen() }
            }
            Tab("Settings", systemImage: "gearshape.fill") {
                NavigationStack { SettingsScreen() }
            }
        }
        .environment(store)
    }
}

#Preview {
    SeaweedRootView(store: .preview())
}
