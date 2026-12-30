import Foundation

/// A color a category can wear. Names only: the UI maps them to real colors.
public enum TagColor: String, CaseIterable, Identifiable, Codable, Sendable {
    case rose, orange, amber, green, teal, blue, indigo, purple, gray
    public var id: String { rawValue }
}

/// A group of projects, like Home, Work or Family.
public struct ProjectCategory: Identifiable, Hashable, Codable, Sendable {
    public let id: UUID
    public var name: String
    public var color: TagColor
    public var systemImage: String

    public init(id: UUID = UUID(), name: String, color: TagColor = .blue, systemImage: String = "folder.fill") {
        self.id = id
        self.name = name
        self.color = color
        self.systemImage = systemImage
    }

    /// Created on first launch so the app isn't empty of structure.
    public static let starters: [ProjectCategory] = [
        ProjectCategory(name: String(localized: "Home"), color: .teal, systemImage: "house.fill"),
        ProjectCategory(name: String(localized: "Work"), color: .indigo, systemImage: "briefcase.fill"),
        ProjectCategory(name: String(localized: "Family"), color: .rose, systemImage: "figure.2.and.child.holdinghands"),
        ProjectCategory(name: String(localized: "Errands"), color: .orange, systemImage: "cart.fill"),
    ]

    /// Symbols offered when making a category.
    public static let symbols = [
        "folder.fill", "house.fill", "briefcase.fill", "cart.fill", "car.fill", "hammer.fill",
        "paintbrush.fill", "leaf.fill", "heart.fill", "gift.fill", "airplane", "graduationcap.fill",
        "pawprint.fill", "figure.2.and.child.holdinghands", "wrench.and.screwdriver.fill", "camera.fill",
    ]
}

/// One step in a project's checklist.
public struct ProjectTask: Identifiable, Hashable, Codable, Sendable {
    public let id: UUID
    public var text: String
    public var isDone: Bool

    public init(id: UUID = UUID(), text: String, isDone: Bool = false) {
        self.id = id
        self.text = text
        self.isDone = isDone
    }
}

/// Money spent on a project.
public struct ProjectExpense: Identifiable, Hashable, Codable, Sendable {
    public let id: UUID
    public var title: String
    public var amount: Decimal
    public var date: Date

    public init(id: UUID = UUID(), title: String, amount: Decimal, date: Date = .now) {
        self.id = id
        self.title = title
        self.amount = amount
        self.date = date
    }
}

/// A photo's details. The image itself is loaded on demand, because projects can hold many.
public struct PhotoInfo: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var caption: String
    public var date: Date

    public init(id: UUID = UUID(), caption: String = "", date: Date = .now) {
        self.id = id
        self.caption = caption
        self.date = date
    }
}

/// Something to get done, with a checklist, photos and an optional budget.
public struct Project: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var notes: String
    public var categoryID: ProjectCategory.ID?
    public var isFavorite: Bool
    public var isUrgent: Bool
    public var isArchived: Bool
    public var created: Date
    /// `nil` when the project has no budget.
    public var budget: Decimal?
    public var tasks: [ProjectTask]
    public var expenses: [ProjectExpense]
    /// Oldest first. Managed by the store, not saved with the project.
    public var photos: [PhotoInfo]

    public init(id: UUID = UUID(), name: String, notes: String = "", categoryID: ProjectCategory.ID? = nil,
                isFavorite: Bool = false, isUrgent: Bool = false, isArchived: Bool = false, created: Date = .now,
                budget: Decimal? = nil, tasks: [ProjectTask] = [], expenses: [ProjectExpense] = [], photos: [PhotoInfo] = []) {
        self.id = id
        self.name = name
        self.notes = notes
        self.categoryID = categoryID
        self.isFavorite = isFavorite
        self.isUrgent = isUrgent
        self.isArchived = isArchived
        self.created = created
        self.budget = budget
        self.tasks = tasks
        self.expenses = expenses
        self.photos = photos
    }

    public var doneCount: Int { tasks.filter(\.isDone).count }
    public var openCount: Int { tasks.count - doneCount }

    /// 0...1, or `nil` with no tasks.
    public var progress: Double? {
        tasks.isEmpty ? nil : Double(doneCount) / Double(tasks.count)
    }

    public var isComplete: Bool { !tasks.isEmpty && openCount == 0 }

    public var spent: Decimal { expenses.reduce(0) { $0 + $1.amount } }

    /// Budget minus spending; negative when over. `nil` without a budget.
    public var remaining: Decimal? { budget.map { $0 - spent } }

    /// Share of the budget spent, capped at 1 for drawing. `nil` without a positive budget.
    public var budgetUsed: Double? {
        guard let budget, budget > 0 else { return nil }
        return min(1, NSDecimalNumber(decimal: spent / budget).doubleValue)
    }

    public var isOverBudget: Bool { (remaining ?? 0) < 0 }

    /// Moves finished tasks below open ones, keeping each group's order.
    public mutating func sortDoneToBottom() {
        tasks = tasks.filter { !$0.isDone } + tasks.filter(\.isDone)
    }

    /// Matches the name, notes and task text, ignoring case and accents.
    public func matches(_ query: String) -> Bool {
        let terms = query.split(whereSeparator: \.isWhitespace)
        guard !terms.isEmpty else { return true }
        let text = ([name, notes] + tasks.map(\.text)).joined(separator: "\n")
        return terms.allSatisfy { text.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }
}

/// A head start for common projects.
public struct ProjectTemplate: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let systemImage: String
    public let categoryName: String
    public let budget: Decimal?
    public let tasks: [String]

    public static let library: [ProjectTemplate] = [
        ProjectTemplate(id: "grocery", name: String(localized: "Grocery Run"), systemImage: "cart.fill",
                        categoryName: String(localized: "Errands"), budget: 150,
                        tasks: [String(localized: "Check the fridge"), String(localized: "Write the list"),
                                String(localized: "Bring bags"), String(localized: "Put everything away")]),
        ProjectTemplate(id: "fix", name: String(localized: "Quick Fix"), systemImage: "hammer.fill",
                        categoryName: String(localized: "Home"), budget: 50,
                        tasks: [String(localized: "Photograph the problem"), String(localized: "Get parts and tools"),
                                String(localized: "Fix it"), String(localized: "Photograph the result")]),
        ProjectTemplate(id: "car", name: String(localized: "Car Maintenance"), systemImage: "car.fill",
                        categoryName: String(localized: "Home"), budget: 100,
                        tasks: [String(localized: "Check tire pressure"), String(localized: "Check oil and fluids"),
                                String(localized: "Book a service"), String(localized: "Keep the receipt")]),
        ProjectTemplate(id: "move", name: String(localized: "Moving Day"), systemImage: "shippingbox.fill",
                        categoryName: String(localized: "Family"), budget: nil,
                        tasks: [String(localized: "Photograph each room"), String(localized: "Pack and label boxes"),
                                String(localized: "Forward the mail"), String(localized: "Read the meters")]),
    ]

    /// A new project from this template, filed under the category with the same name if there is one.
    public func makeProject(categories: [ProjectCategory]) -> Project {
        let category = categories.first { $0.name.localizedCaseInsensitiveCompare(categoryName) == .orderedSame }
        return Project(name: name, categoryID: category?.id, budget: budget,
                       tasks: tasks.map { ProjectTask(text: $0) })
    }
}

public enum PhotoDoSettingsKeys {
    /// Bool: move checked tasks to the bottom of the list.
    public static let doneToBottom = "photodo.doneToBottom"
}
