import Charts
import SwiftUI
import SeaweedData
import SeaweedModel
import SeaweedScan
import SeaweedUI

/// The dashboard: what's left to spend this month, how fast it's going, and where it went.
public struct HomeScreen: View {
    @Environment(BudgetStore.self) private var store
    @State private var addingExpense = false
    @State private var editingIncome = false
    @State private var receiptSource: ReceiptSource?
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        let budget = store.budget()
        let code = store.currencyCode
        ScrollView {
            VStack(spacing: 16) {
                if store.income == nil {
                    // Until there's an income, the pace and chart would only show misleading zeros.
                    IncomePrompt { editingIncome = true }
                } else {
                    Headline(budget: budget, currencyCode: code)
                    PaceCard(budget: budget, currencyCode: code)
                    SpendingChart(budget: budget, expenses: store.expenses)
                }
                BreakdownCard(budget: budget, currencyCode: code) { editingIncome = true }
                RecentCard(expenses: Array(store.expenses.prefix(5)), currencyCode: code)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Seaweed")
        // The add buttons float over the content on the Liquid Glass control layer.
        .safeAreaInset(edge: .bottom) {
            GlassEffectContainer(spacing: 12) {
                HStack(spacing: 12) {
                    // Tap to scan with the camera; press and hold to pick a photo instead.
                    Menu {
                        Button("Scan Receipt", systemImage: "doc.text.viewfinder") { receiptSource = .camera }
                        Button("Choose Receipt Photo", systemImage: "photo") { receiptSource = .photoLibrary }
                    } label: {
                        Image(systemName: "camera.fill")
                            .font(.headline)
                            .frame(width: 30, height: 30)
                    } primaryAction: {
                        receiptSource = .camera
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Scan Receipt")

                    Button {
                        addingExpense = true
                    } label: {
                        Label("Add Expense", systemImage: "plus")
                            .font(.headline)
                            // The dark-mode accent is a bright teal; black text on it reads far better than white.
                            .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glassProminent)
                }
            }
            .padding(.bottom, 8)
        }
        .receiptScanner(source: $receiptSource, currencyCode: code) { store.save($0) }
        .sheet(isPresented: $addingExpense) {
            ExpenseEditor(currencyCode: code) { store.save($0) }
        }
        .sheet(isPresented: $editingIncome) {
            IncomeEditor(income: store.income, currencyCode: code) { store.income = $0 }
        }
    }
}

// MARK: - Headline

private struct Headline: View {
    let budget: MonthBudget
    let currencyCode: String

    var body: some View {
        VStack(spacing: 6) {
            Text("Left to spend in \(budget.monthStart.formatted(.dateTime.month(.wide)))")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            Text(budget.left.money(currencyCode))
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(budget.left < 0 ? Color.red : Color.primary)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .contentTransition(.numericText())
            if budget.left > 0 {
                Text("About \(budget.perDay.money(currencyCode)) a day for ^[\(budget.daysLeft) day](inflect: true)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Pace

private struct PaceCard: View {
    let budget: MonthBudget
    let currencyCode: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .foregroundStyle(tint)
            PaceBar(spent: budget.spentFraction, month: budget.monthProgress, tint: tint)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private var title: LocalizedStringKey {
        switch budget.pace {
        case .onTrack: "On track"
        case .fast: "Spending fast"
        case .over: "Over budget"
        }
    }

    private var symbol: String {
        switch budget.pace {
        case .onTrack: "checkmark.circle.fill"
        case .fast: "hare.fill"
        case .over: "exclamationmark.triangle.fill"
        }
    }

    private var tint: Color {
        switch budget.pace {
        case .onTrack: .green
        case .fast: .orange
        case .over: .red
        }
    }

    private var detail: LocalizedStringKey {
        let spent = budget.spentFraction.formatted(.percent.precision(.fractionLength(0)))
        let month = budget.monthProgress.formatted(.percent.precision(.fractionLength(0)))
        if budget.spendable <= 0 {
            return "Your bills use up all of your income. Check your income and bills in Settings and Bills."
        }
        if budget.left < 0 {
            return "You've spent \((-budget.left).money(currencyCode)) more than this month allows."
        }
        return "You've used \(spent) of your money, and \(month) of the month has gone."
    }
}

/// A bar filled to the share of money spent, with a tick for how far through the month we are.
private struct PaceBar: View {
    let spent: Double
    let month: Double
    let tint: Color

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.fill.tertiary)
                Capsule().fill(tint.gradient)
                    .frame(width: geometry.size.width * min(max(spent, 0), 1))
                // "Today" marker.
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(.primary)
                    .frame(width: 3, height: 22)
                    .offset(x: geometry.size.width * min(month, 1) - 1.5)
            }
        }
        .frame(height: 14)
        .padding(.vertical, 4)
        .accessibilityHidden(true)
    }
}

// MARK: - Chart

/// Running total of spending this month against an even pace from zero to the spendable amount.
private struct SpendingChart: View {
    let budget: MonthBudget
    let expenses: [Expense]

    private struct Point: Identifiable {
        let date: Date
        let total: Double
        var id: Date { date }
    }

    var body: some View {
        let calendar = Calendar.current
        let monthEnd = calendar.date(byAdding: .month, value: 1, to: budget.monthStart) ?? budget.monthStart
        let points = runningTotals(calendar: calendar)

        VStack(alignment: .leading, spacing: 8) {
            Text("This month")
                .font(.headline)
            Chart {
                if budget.spendable > 0 {
                    LineMark(x: .value("Day", budget.monthStart), y: .value("Even pace", 0), series: .value("Series", "Even pace"))
                        .foregroundStyle(Color.gray)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    LineMark(x: .value("Day", monthEnd), y: .value("Even pace", budget.spendable.doubleValue), series: .value("Series", "Even pace"))
                        .foregroundStyle(Color.gray)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                }
                ForEach(points) { point in
                    AreaMark(x: .value("Day", point.date), y: .value("Spent", point.total))
                        .foregroundStyle(Color.accentColor.opacity(0.15).gradient)
                        .interpolationMethod(.stepEnd)
                    LineMark(x: .value("Day", point.date), y: .value("Spent", point.total), series: .value("Series", "Spent"))
                        .foregroundStyle(Color.accentColor)
                        .interpolationMethod(.stepEnd)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                }
            }
            .chartXScale(domain: budget.monthStart...monthEnd)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.day())
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let amount = value.as(Double.self) {
                            Text(amount, format: .number.notation(.compactName))
                        }
                    }
                }
            }
            .frame(height: 180)
            .accessibilityLabel("Spending this month")
            .accessibilityValue("\(budget.spent.doubleValue, format: .number.precision(.fractionLength(0))) spent so far")

            HStack(spacing: 16) {
                LegendItem(label: "Spent", style: .solid)
                if budget.spendable > 0 {
                    LegendItem(label: "Even pace", style: .dashed)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .card()
    }

    /// One point at the start of the month, then one per day with spending, up to now.
    private func runningTotals(calendar: Calendar) -> [Point] {
        let thisMonth = expenses.filter { $0.date >= budget.monthStart && $0.date <= budget.date }
        let byDay = Dictionary(grouping: thisMonth) { calendar.startOfDay(for: $0.date) }
        var total = 0.0
        var points = [Point(date: budget.monthStart, total: 0)]
        for day in byDay.keys.sorted() {
            total += byDay[day, default: []].reduce(0) { $0 + $1.amount.doubleValue }
            points.append(Point(date: day, total: total))
        }
        points.append(Point(date: budget.date, total: total))
        return points
    }
}

private struct LegendItem: View {
    enum Style { case solid, dashed }
    let label: LocalizedStringKey
    let style: Style

    var body: some View {
        HStack(spacing: 6) {
            Path { path in
                path.move(to: CGPoint(x: 0, y: 1.5))
                path.addLine(to: CGPoint(x: 16, y: 1.5))
            }
            .stroke(style == .solid ? Color.accentColor : Color.gray,
                    style: StrokeStyle(lineWidth: style == .solid ? 2.5 : 1.5, dash: style == .solid ? [] : [4, 3]))
            .frame(width: 16, height: 3)
            Text(label)
        }
    }
}

// MARK: - Breakdown

/// Income → bills → spendable → spent → left, so the headline number is easy to trust.
private struct BreakdownCard: View {
    let budget: MonthBudget
    let currencyCode: String
    let editIncome: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("How it adds up")
                .font(.headline)
            Button(action: editIncome) {
                row("Income", budget.income, systemImage: "arrow.down.circle.fill", tint: .green)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edits your monthly income")
            row("Bills", -budget.fixedCosts, systemImage: "calendar.badge.clock", tint: .orange)
            Divider()
            row("To spend this month", budget.spendable, bold: true)
            row("Spent so far", -budget.spent, systemImage: "cart.fill", tint: .blue)
            Divider()
            row("Left", budget.left, bold: true)

            if budget.spent > 0 {
                NeedsWantsBar(needs: budget.spentOnNeeds, wants: budget.spentOnWants, currencyCode: currencyCode)
                    .padding(.top, 6)
            }
        }
        .card()
    }

    private func row(_ title: LocalizedStringKey, _ amount: Decimal, systemImage: String? = nil, tint: Color = .clear, bold: Bool = false) -> some View {
        HStack {
            if let systemImage {
                Image(systemName: systemImage).foregroundStyle(tint).frame(width: 22)
            }
            Text(title)
            Spacer()
            Text(amount.money(currencyCode))
                .monospacedDigit()
                .foregroundStyle(amount < 0 && bold ? Color.red : Color.primary)
        }
        .font(bold ? .body.weight(.semibold) : .body)
        .contentShape(.rect)
    }
}

private struct NeedsWantsBar: View {
    let needs: Decimal
    let wants: Decimal
    let currencyCode: String

    var body: some View {
        let total = max((needs + wants).doubleValue, 0.01)
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geometry in
                HStack(spacing: 2) {
                    Rectangle().fill(Color.blue.gradient)
                        .frame(width: geometry.size.width * needs.doubleValue / total)
                    Rectangle().fill(Color.pink.gradient)
                }
                .clipShape(.capsule)
            }
            .frame(height: 10)
            HStack {
                Label { Text("Needs \(needs.money(currencyCode))") } icon: { Circle().fill(.blue).frame(width: 8) }
                Spacer()
                Label { Text("Wants \(wants.money(currencyCode))") } icon: { Circle().fill(.pink).frame(width: 8) }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .labelStyle(.titleAndIcon)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Recent

private struct RecentCard: View {
    let expenses: [Expense]
    let currencyCode: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent")
                .font(.headline)
            if expenses.isEmpty {
                Text("Nothing spent yet. Tap Add Expense when you buy something.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(expenses) { expense in
                    ExpenseRow(expense: expense, currencyCode: currencyCode, showsDay: true)
                }
            }
        }
        .card()
    }
}

private struct IncomePrompt: View {
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Start with your income", systemImage: "leaf.fill")
                .font(.headline)
                .foregroundStyle(Color.accentColor)
            Text("Seaweed takes your bills off your monthly income first, so you always see the money you can really spend.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("Set Monthly Income", action: action)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private extension View {
    /// Content cards are solid, not glass: glass is for the floating controls.
    func card() -> some View {
        padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }
}

#Preview {
    NavigationStack { HomeScreen() }
        .environment(BudgetStore.preview())
}

#Preview("First launch") {
    NavigationStack { HomeScreen() }
        .environment(BudgetStore(inMemory: true))
}
