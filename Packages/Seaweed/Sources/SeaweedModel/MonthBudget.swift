import Foundation

/// The month at a glance: income, minus bills, minus what's been spent so far.
///
/// Seaweed takes every recurring bill off the income up front. What remains is the money the
/// user can actually spend this month, so the main number never looks better than it is.
public struct MonthBudget: Sendable, Equatable {
    /// How spending compares with how far through the month we are.
    public enum Pace: Sendable, Equatable {
        /// Spending is in line with the calendar, or slower.
        case onTrack
        /// More than 10 points ahead of the calendar, e.g. 60% spent on day 12 of 30.
        case fast
        /// More has been spent than the month allows.
        case over
    }

    public let income: Decimal
    /// All bills converted to a monthly cost.
    public let fixedCosts: Decimal
    /// Day-to-day spending in this month.
    public let spent: Decimal
    public let spentOnNeeds: Decimal
    public let spentOnWants: Decimal
    /// Fraction of the month that has passed, counting today as passed (0...1).
    public let monthProgress: Double
    /// Days left including today; at least 1.
    public let daysLeft: Int
    /// The first instant of the month.
    public let monthStart: Date
    /// The moment these numbers were worked out for ("today").
    public let date: Date

    public init(
        income: Decimal, bills: [Bill], expenses: [Expense],
        on date: Date = .now, calendar: Calendar = .current
    ) {
        let interval = calendar.dateInterval(of: .month, for: date)
            ?? DateInterval(start: date, duration: 30 * 86_400)
        let days = calendar.range(of: .day, in: .month, for: date)?.count ?? 30
        let today = calendar.component(.day, from: date)
        let inMonth = expenses.filter { interval.contains($0.date) }

        self.income = income
        fixedCosts = bills.reduce(0) { $0 + $1.monthlyAmount }
        spent = inMonth.reduce(0) { $0 + $1.amount }
        spentOnNeeds = inMonth.filter { $0.kind == .need }.reduce(0) { $0 + $1.amount }
        spentOnWants = inMonth.filter { $0.kind == .want }.reduce(0) { $0 + $1.amount }
        monthProgress = Double(today) / Double(days)
        daysLeft = max(days - today + 1, 1)
        monthStart = interval.start
        self.date = date
    }

    /// Income after bills: the money available for the whole month.
    public var spendable: Decimal { income - fixedCosts }

    /// What's left to spend this month. Negative when overspent.
    public var left: Decimal { spendable - spent }

    /// How much can be spent each remaining day (including today) to end the month at zero.
    public var perDay: Decimal {
        left > 0 ? Self.round(left / Decimal(daysLeft)) : 0
    }

    /// Fraction of the spendable money already used. 0 when there's nothing to spend.
    public var spentFraction: Double {
        guard spendable > 0 else { return spent > 0 ? 1 : 0 }
        return (spent / spendable).doubleValue
    }

    public var pace: Pace {
        // No money to spend (bills use it all, or no income) is over budget, never "on track".
        if left < 0 || spendable <= 0 { return .over }
        return spentFraction > monthProgress + 0.1 ? .fast : .onTrack
    }

    /// Rounds to cents, which suits nearly every currency for display.
    static func round(_ value: Decimal) -> Decimal {
        var value = value
        var result = Decimal()
        NSDecimalRound(&result, &value, 2, .down)
        return result
    }
}

extension Decimal {
    /// For charts and progress views; money math stays in `Decimal`.
    public var doubleValue: Double { NSDecimalNumber(decimal: self).doubleValue }
}
