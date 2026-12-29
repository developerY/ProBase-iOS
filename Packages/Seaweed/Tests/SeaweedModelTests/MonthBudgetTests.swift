import Foundation
import Testing
@testable import SeaweedModel

struct BillTests {
    @Test(arguments: [
        (BillFrequency.monthly, Decimal(100), Decimal(100)),
        (.yearly, 120, 10),
        (.quarterly, 30, 10),
        (.weekly, 12, 52),
        (.everyTwoWeeks, 6, 13),
    ])
    func monthlyAmount(frequency: BillFrequency, amount: Decimal, expected: Decimal) {
        #expect(Bill(name: "Test", amount: amount, frequency: frequency, category: .other).monthlyAmount == expected)
    }
}

struct MonthBudgetTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func day(_ day: Int, month: Int = 4) -> Date {
        calendar.date(from: DateComponents(year: 2027, month: month, day: day, hour: 12))!
    }

    private let bills = [
        Bill(name: "Rent", amount: 1_500, category: .housing),
        Bill(name: "Insurance", amount: 1_200, frequency: .yearly, category: .insurance),
    ]

    @Test func takesBillsOffIncomeFirst() {
        let budget = MonthBudget(income: 3_000, bills: bills, expenses: [], on: day(1), calendar: calendar)
        #expect(budget.fixedCosts == 1_600)
        #expect(budget.spendable == 1_400)
        #expect(budget.left == 1_400)
    }

    @Test func countsOnlyThisMonthsExpenses() {
        let expenses = [
            Expense(amount: 50, category: .groceries, date: day(3)),
            Expense(amount: 20, category: .dining, date: day(5)),
            Expense(amount: 999, category: .shopping, date: day(28, month: 3)),
        ]
        let budget = MonthBudget(income: 3_000, bills: bills, expenses: expenses, on: day(10), calendar: calendar)
        #expect(budget.spent == 70)
        #expect(budget.spentOnNeeds == 50)
        #expect(budget.spentOnWants == 20)
        #expect(budget.left == 1_330)
    }

    @Test func perDaySpreadsWhatsLeftOverRemainingDaysIncludingToday() {
        // April has 30 days; on the 21st there are 10 days left including today.
        let budget = MonthBudget(income: 1_000, bills: [], expenses: [], on: day(21), calendar: calendar)
        #expect(budget.daysLeft == 10)
        #expect(budget.perDay == 100)
    }

    @Test func perDayRoundsDownToCents() {
        // 100 / 3 days = 33.333…, shown as 33.33 so the days never add up to more than is left.
        let budget = MonthBudget(income: 100, bills: [], expenses: [], on: day(28), calendar: calendar)
        #expect(budget.perDay == Decimal(string: "33.33"))
    }

    @Test func lastDayOfMonthStillHasOneDay() {
        let budget = MonthBudget(income: 100, bills: [], expenses: [], on: day(30), calendar: calendar)
        #expect(budget.daysLeft == 1)
        #expect(budget.perDay == 100)
    }

    @Test func paceFollowsTheCalendar() {
        let onTrack = MonthBudget(income: 1_000, bills: [], expenses: [Expense(amount: 500, category: .groceries, date: day(15))], on: day(15), calendar: calendar)
        #expect(onTrack.pace == .onTrack)

        let fast = MonthBudget(income: 1_000, bills: [], expenses: [Expense(amount: 700, category: .shopping, date: day(15))], on: day(15), calendar: calendar)
        #expect(fast.pace == .fast)

        let over = MonthBudget(income: 1_000, bills: [], expenses: [Expense(amount: 1_001, category: .shopping, date: day(15))], on: day(15), calendar: calendar)
        #expect(over.pace == .over)
        #expect(over.left == -1)
        #expect(over.perDay == 0)
    }

    @Test func billsBiggerThanIncomeAreOverWithNoSpending() {
        let budget = MonthBudget(income: 1_000, bills: bills, expenses: [], on: day(1), calendar: calendar)
        #expect(budget.spendable == -600)
        #expect(budget.pace == .over)
        #expect(budget.spentFraction == 0)
    }

    @Test func expenseKindDefaultsFromCategory() {
        #expect(Expense(amount: 1, category: .groceries).kind == .need)
        #expect(Expense(amount: 1, category: .dining).kind == .want)
        #expect(Expense(amount: 1, category: .dining, kind: .need).kind == .need)
    }
}

struct MonthBudgetEdgeTests {
    @Test func nothingToSpendIsNeverOnTrack() {
        let budget = MonthBudget(income: 0, bills: [], expenses: [])
        #expect(budget.pace == .over)
        #expect(budget.perDay == 0)
    }
}
