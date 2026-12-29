import SwiftUI
import SeaweedModel

extension Decimal {
    /// Formats the amount in the given currency, e.g. "$1,234.50" or "1.234,50 €".
    public func money(_ currencyCode: String) -> String {
        formatted(.currency(code: currencyCode))
    }

    /// Whole units only, e.g. "$1,235", for big headline numbers.
    public func moneyRounded(_ currencyCode: String) -> String {
        formatted(.currency(code: currencyCode).precision(.fractionLength(0)))
    }
}

extension SpendingCategory {
    public var title: LocalizedStringKey {
        switch self {
        case .groceries: "Groceries"
        case .dining: "Eating Out"
        case .transport: "Transport"
        case .shopping: "Shopping"
        case .fun: "Fun"
        case .health: "Health"
        case .home: "Home"
        case .gifts: "Gifts"
        case .other: "Other"
        }
    }

    public var tint: Color {
        switch self {
        case .groceries: .green
        case .dining: .orange
        case .transport: .blue
        case .shopping: .pink
        case .fun: .purple
        case .health: .red
        case .home: .brown
        case .gifts: .indigo
        case .other: .gray
        }
    }
}

extension BillCategory {
    public var title: LocalizedStringKey {
        switch self {
        case .housing: "Housing"
        case .utilities: "Utilities"
        case .phoneAndInternet: "Phone & Internet"
        case .transport: "Transport"
        case .insurance: "Insurance"
        case .subscriptions: "Subscriptions"
        case .debt: "Loans & Cards"
        case .other: "Other"
        }
    }

    public var tint: Color {
        switch self {
        case .housing: .brown
        case .utilities: .yellow
        case .phoneAndInternet: .cyan
        case .transport: .blue
        case .insurance: .teal
        case .subscriptions: .purple
        case .debt: .red
        case .other: .gray
        }
    }
}

extension BillFrequency {
    public var title: LocalizedStringKey {
        switch self {
        case .weekly: "Weekly"
        case .everyTwoWeeks: "Every 2 Weeks"
        case .monthly: "Monthly"
        case .quarterly: "Every 3 Months"
        case .yearly: "Yearly"
        }
    }
}

extension SpendingKind {
    public var title: LocalizedStringKey {
        switch self {
        case .need: "Need"
        case .want: "Want"
        }
    }
}

/// A category symbol on a tinted rounded square, used in list rows.
public struct CategoryIcon: View {
    private let systemImage: String
    private let tint: Color
    private let size: CGFloat

    public init(systemImage: String, tint: Color, size: CGFloat = 36) {
        self.systemImage = systemImage
        self.tint = tint
        self.size = size
    }

    public var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tint.gradient, in: .rect(cornerRadius: size * 0.28))
            .accessibilityHidden(true)
    }
}
