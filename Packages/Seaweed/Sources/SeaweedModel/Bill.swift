import Foundation

/// How often a recurring bill is charged.
public enum BillFrequency: String, CaseIterable, Codable, Sendable, Identifiable {
    case weekly
    case everyTwoWeeks
    case monthly
    case quarterly
    case yearly

    public var id: String { rawValue }

    /// How many times the bill is charged in a year.
    public var timesPerYear: Decimal {
        switch self {
        case .weekly: 52
        case .everyTwoWeeks: 26
        case .monthly: 12
        case .quarterly: 4
        case .yearly: 1
        }
    }
}

/// What a bill is for. Used for grouping and icons.
public enum BillCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case housing
    case utilities
    case phoneAndInternet
    case transport
    case insurance
    case subscriptions
    case debt
    case other

    public var id: String { rawValue }

    /// SF Symbol for the category.
    public var systemImage: String {
        switch self {
        case .housing: "house.fill"
        case .utilities: "bolt.fill"
        case .phoneAndInternet: "wifi"
        case .transport: "car.fill"
        case .insurance: "shield.fill"
        case .subscriptions: "play.rectangle.fill"
        case .debt: "creditcard.fill"
        case .other: "doc.text.fill"
        }
    }
}

/// A fixed cost that repeats, such as rent or a streaming subscription.
public struct Bill: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var name: String
    /// The amount charged each time, in the user's currency.
    public var amount: Decimal
    public var frequency: BillFrequency
    public var category: BillCategory

    public init(id: UUID = UUID(), name: String, amount: Decimal, frequency: BillFrequency = .monthly, category: BillCategory) {
        self.id = id
        self.name = name
        self.amount = amount
        self.frequency = frequency
        self.category = category
    }

    /// The bill's average cost per month. A weekly $10 bill costs $43.33 a month, not $40.
    public var monthlyAmount: Decimal {
        frequency == .monthly ? amount : amount * frequency.timesPerYear / 12
    }
}

extension Bill {
    /// Common bills offered when the list is empty, so setup takes a few taps.
    /// They have no amount; the user fills that in.
    public static let suggestions: [(name: String, category: BillCategory)] = [
        ("Rent or mortgage", .housing),
        ("Electricity", .utilities),
        ("Water", .utilities),
        ("Phone", .phoneAndInternet),
        ("Internet", .phoneAndInternet),
        ("Car insurance", .insurance),
        ("Health insurance", .insurance),
        ("Transit pass", .transport),
        ("Streaming", .subscriptions),
    ]
}
