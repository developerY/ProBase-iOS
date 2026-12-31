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
        .alert(
            alertTitle,
            isPresented: Binding(get: { store.problem != nil }, set: { if !$0 { store.problem = nil } }),
            presenting: store.problem
        ) { _ in
            Button("OK") {}
        } message: { problem in
            Text(alertMessage(for: problem))
        }
    }

    private var alertTitle: LocalizedStringKey {
        store.problem == .couldNotSave ? "Couldn't Save" : "Couldn't Open Your Budget"
    }

    private func alertMessage(for problem: StorageProblem) -> LocalizedStringKey {
        switch problem {
        case .couldNotOpen where store.isTemporary:
            "Your saved bills and expenses couldn't be opened. They haven't been deleted, but anything you add now won't be kept after you close SeaWeed.\n\nClose SeaWeed and open it again. If this keeps happening, restart your device or email Developer@ZoeWave.com."
        case .couldNotOpen:
            "Some of your saved bills and expenses couldn't be read, so they may be missing from this screen. They haven't been deleted.\n\nClose SeaWeed and open it again. If this keeps happening, email Developer@ZoeWave.com."
        case .couldNotSave:
            "Your last change wasn't saved and may be gone the next time you open SeaWeed. Check that your device has free storage, then try again."
        }
    }
}

#Preview {
    SeaweedRootView(store: .preview())
}

#Preview("Storage problem") {
    let store = BudgetStore.preview()
    store.problem = .couldNotSave
    return SeaweedRootView(store: store)
}
