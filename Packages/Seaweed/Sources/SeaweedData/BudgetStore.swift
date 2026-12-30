import Foundation
import Observation
import SwiftData
import SeaweedModel

/// Bills, expenses, income and currency for every Seaweed screen.
/// Features depend on this type, never on SwiftData directly. Everything stays on the device.
@MainActor
@Observable
public final class BudgetStore {
    public private(set) var bills: [Bill] = []
    /// Newest first.
    public private(set) var expenses: [Expense] = []
    public private(set) var lastError: String?

    /// Monthly take-home income. `nil` until the user sets it.
    public var income: Decimal? {
        didSet { defaults.set(income.map { "\($0)" }, forKey: SeaweedSettingsKeys.monthlyIncome) }
    }

    /// ISO 4217 code used to format all amounts.
    public var currencyCode: String {
        didSet { defaults.set(currencyCode, forKey: SeaweedSettingsKeys.currencyCode) }
    }

    /// Pins "today" for App Store screenshots. `nil` (always, in release builds) means the real date.
    public var fixedToday: Date?

    private let context: ModelContext
    private let defaults: UserDefaults

    /// - Parameter inMemory: Use `true` for previews and tests; settings then go to a throwaway suite.
    public init(inMemory: Bool = false) {
        defaults = inMemory ? UserDefaults(suiteName: "seaweed.preview.\(UUID())") ?? .standard : .standard
        income = defaults.string(forKey: SeaweedSettingsKeys.monthlyIncome).flatMap { Decimal(string: $0, locale: Locale(identifier: "en_US_POSIX")) }
        currencyCode = defaults.string(forKey: SeaweedSettingsKeys.currencyCode) ?? SeaweedSettingsKeys.defaultCurrencyCode

        let schema = Schema([BillRecord.self, ExpenseRecord.self])
        do {
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory))
            context = ModelContext(container)
        } catch {
            // Fall back to memory so the app still launches; surface the problem to the UI.
            let fallback = try! ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            context = ModelContext(fallback)
            lastError = error.localizedDescription
        }
        reload()
    }

    /// The current month's numbers.
    public func budget(on date: Date? = nil) -> MonthBudget {
        MonthBudget(income: income ?? 0, bills: bills, expenses: expenses, on: date ?? fixedToday ?? .now)
    }

    // MARK: - Bills

    /// Adds the bill, or updates it if one with the same ID exists.
    public func save(_ bill: Bill) {
        let id = bill.id
        if let existing = try? context.fetch(FetchDescriptor<BillRecord>(predicate: #Predicate { $0.id == id })).first {
            existing.update(from: bill)
        } else {
            context.insert(BillRecord(bill))
        }
        persist()
    }

    public func delete(_ bill: Bill) {
        let id = bill.id
        do {
            try context.delete(model: BillRecord.self, where: #Predicate { $0.id == id })
        } catch {
            lastError = error.localizedDescription
        }
        persist()
    }

    // MARK: - Expenses

    /// Adds the expense, or updates it if one with the same ID exists.
    public func save(_ expense: Expense) {
        let id = expense.id
        if let existing = try? context.fetch(FetchDescriptor<ExpenseRecord>(predicate: #Predicate { $0.id == id })).first {
            existing.update(from: expense)
        } else {
            context.insert(ExpenseRecord(expense))
        }
        persist()
    }

    public func delete(_ expense: Expense) {
        let id = expense.id
        do {
            try context.delete(model: ExpenseRecord.self, where: #Predicate { $0.id == id })
        } catch {
            lastError = error.localizedDescription
        }
        persist()
    }

    // MARK: - Storage

    private func persist() {
        do {
            try context.save()
        } catch {
            lastError = error.localizedDescription
        }
        reload()
    }

    private func reload() {
        do {
            bills = try context.fetch(FetchDescriptor<BillRecord>(sortBy: [SortDescriptor(\.createdAt)])).map(\.bill)
            expenses = try context.fetch(FetchDescriptor<ExpenseRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])).map(\.expense)
        } catch {
            lastError = error.localizedDescription
        }
    }
}

extension BudgetStore {
    /// A store with a realistic month of data, for SwiftUI previews.
    public static func preview(on date: Date = .now) -> BudgetStore {
        let store = BudgetStore(inMemory: true)
        store.income = 4_200
        store.currencyCode = "USD"
        [
            Bill(name: "Rent", amount: 1_650, category: .housing),
            Bill(name: "Electricity", amount: 85, category: .utilities),
            Bill(name: "Phone", amount: 45, category: .phoneAndInternet),
            Bill(name: "Internet", amount: 60, category: .phoneAndInternet),
            Bill(name: "Car insurance", amount: 720, frequency: .yearly, category: .insurance),
            Bill(name: "Streaming", amount: Decimal(string: "15.99")!, category: .subscriptions),
        ].forEach(store.save)

        let calendar = Calendar.current
        let today = calendar.component(.day, from: date)
        let samples: [(day: Int, amount: String, category: SpendingCategory, note: String)] = [
            (1, "82.40", .groceries, "Weekly shop"), (2, "14.50", .dining, "Lunch"),
            (3, "38.00", .transport, "Gas"), (5, "23.75", .fun, "Movie"),
            (7, "64.10", .groceries, "Weekly shop"), (9, "120.00", .shopping, "Running shoes"),
            (12, "18.20", .dining, "Coffee and bagel"), (14, "71.35", .groceries, "Weekly shop"),
            (16, "45.00", .gifts, "Birthday present"), (19, "32.60", .health, "Pharmacy"),
            (21, "58.90", .groceries, "Weekly shop"), (24, "27.40", .dining, "Pizza"),
            (27, "40.00", .transport, "Gas"),
        ]
        for sample in samples where sample.day <= today {
            var components = calendar.dateComponents([.year, .month], from: date)
            components.day = sample.day
            components.hour = 12
            guard let day = calendar.date(from: components) else { continue }
            store.save(Expense(amount: Decimal(string: sample.amount)!, category: sample.category, note: sample.note, date: day))
        }
        return store
    }
}
