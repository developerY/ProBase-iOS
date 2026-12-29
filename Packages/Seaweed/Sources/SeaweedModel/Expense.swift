import Foundation

/// Whether a purchase was essential. Seaweed shows the split so wants are easy to spot.
public enum SpendingKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case need
    case want

    public var id: String { rawValue }
}

/// What day-to-day money was spent on.
public enum SpendingCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case groceries
    case dining
    case transport
    case shopping
    case fun
    case health
    case home
    case gifts
    case other

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .groceries: "cart.fill"
        case .dining: "fork.knife"
        case .transport: "bus.fill"
        case .shopping: "bag.fill"
        case .fun: "ticket.fill"
        case .health: "cross.case.fill"
        case .home: "sofa.fill"
        case .gifts: "gift.fill"
        case .other: "ellipsis.circle.fill"
        }
    }

    /// The usual kind for this category; the user can change it per expense.
    public var defaultKind: SpendingKind {
        switch self {
        case .groceries, .transport, .health, .home: .need
        case .dining, .shopping, .fun, .gifts, .other: .want
        }
    }
}

/// One day-to-day purchase. Bills are tracked separately and never appear here.
public struct Expense: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var amount: Decimal
    public var category: SpendingCategory
    public var kind: SpendingKind
    public var note: String
    public var date: Date

    public init(
        id: UUID = UUID(), amount: Decimal, category: SpendingCategory,
        kind: SpendingKind? = nil, note: String = "", date: Date = .now
    ) {
        self.id = id
        self.amount = amount
        self.category = category
        self.kind = kind ?? category.defaultKind
        self.note = note
        self.date = date
    }
}
