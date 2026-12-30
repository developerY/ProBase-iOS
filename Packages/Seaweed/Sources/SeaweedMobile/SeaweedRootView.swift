import SwiftUI
import SeaweedBills
import SeaweedData
import SeaweedHome
import SeaweedSettings
import SeaweedSpending

/// The app's tabs. Owns the single `BudgetStore` and shares it through the environment.
public struct SeaweedRootView: View {
    private enum Section: Int, Hashable {
        case home, spending, bills, settings
    }

    @State private var store: BudgetStore
    @State private var selection: Section

    public init() {
        var store = BudgetStore()
        var selection = Section.home
        #if DEBUG
        // App Store screenshots: `-SeaweedSampleData` starts with a realistic month in memory
        // (the real store is untouched), `-SeaweedDate yyyy-MM-dd` pins "today" so the month isn't
        // nearly over, and `-SeaweedTab 0...3` opens a tab. Debug builds only.
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-SeaweedSampleData") {
            var today = Date.now
            if let index = arguments.firstIndex(of: "-SeaweedDate"), arguments.indices.contains(index + 1),
               let day = try? Date(arguments[index + 1] + "T12:00:00Z", strategy: .iso8601) {
                today = day
            }
            store = .preview(on: today)
            store.fixedToday = today
        }
        if let index = arguments.firstIndex(of: "-SeaweedTab"), arguments.indices.contains(index + 1),
           let raw = Int(arguments[index + 1]), let tab = Section(rawValue: raw) {
            selection = tab
        }
        #endif
        _store = State(initialValue: store)
        _selection = State(initialValue: selection)
    }

    init(store: BudgetStore) {
        _store = State(initialValue: store)
        _selection = State(initialValue: .home)
    }

    public var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "leaf.fill", value: .home) {
                NavigationStack { HomeScreen() }
            }
            Tab("Spending", systemImage: "cart.fill", value: .spending) {
                NavigationStack { SpendingScreen() }
            }
            Tab("Bills", systemImage: "calendar.badge.clock", value: .bills) {
                NavigationStack { BillsScreen() }
            }
            Tab("Settings", systemImage: "gearshape.fill", value: .settings) {
                NavigationStack { SettingsScreen() }
            }
        }
        .environment(store)
    }
}

#Preview {
    SeaweedRootView(store: .preview())
}
