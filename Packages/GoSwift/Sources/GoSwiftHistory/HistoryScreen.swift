import Charts
import SwiftUI
import GoSwiftModel
import GoSwiftData
import GoSwiftUI

/// The last seven days of caffeine and water, and every drink logged.
public struct HistoryScreen: View {
    @Environment(FuelStore.self) private var store
    @AppStorage(GoSwiftSettingsKeys.volumeUnit) private var unitRaw = VolumeUnit.localeDefault.rawValue
    @AppStorage(GoSwiftSettingsKeys.waterGoalMl) private var waterGoalMl = 2000.0
    @State private var metric: IntakeKind = .caffeine
    private let preferences = CaffeinePreferences()

    public init() {}

    private var unit: VolumeUnit { VolumeUnit(rawValue: unitRaw) ?? .milliliters }

    public var body: some View {
        let days = DayTotals.lastDays(7, intakes: store.intakes)
        let settings = preferences.settings
        List {
            Section {
                Picker("Show", selection: $metric) {
                    Text("Caffeine").tag(IntakeKind.caffeine)
                    Text("Water").tag(IntakeKind.water)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                WeekChart(days: days, metric: metric, unit: unit,
                          guide: metric == .caffeine ? settings.dailyLimitMg : unit.fromMilliliters(unit.snappedGoalMl(waterGoalMl)))
                    .frame(height: 200)
                    .padding(.vertical, 8)

                // Average over the days something was logged, so a new log isn't diluted by empty days.
                let values = days.map { metric == .caffeine ? $0.caffeineMg : $0.waterMl }.filter { $0 > 0 }
                let average = values.reduce(0, +) / Double(max(values.count, 1))
                LabeledContent("Daily Average") {
                    Text(metric == .caffeine ? milligrams(average) : unit.format(average))
                }
            } header: {
                Text("Last 7 Days")
            }

            let goalMl = unit.snappedGoalMl(waterGoalMl)
            let summary = WeekSummary(days: days, intakes: store.intakes, dailyLimitMg: settings.dailyLimitMg, waterGoalMl: goalMl)
            if summary.daysLogged > 0 {
                Section {
                    WeekSummaryView(summary: summary, settings: settings)
                } header: {
                    Text("Your Week")
                } footer: {
                    Text("Caffeine late in the day is more likely to still be on board at bedtime.")
                }
            }

            if store.intakes.isEmpty {
                Section {
                    Text("Drinks you log appear here.")
                        .foregroundStyle(.secondary)
                }
            } else {
                ForEach(groupedByDay, id: \.day) { group in
                    Section {
                        ForEach(group.intakes) { intake in
                            IntakeRow(intake)
                        }
                        .onDelete { offsets in
                            for index in offsets { store.delete(group.intakes[index]) }
                        }
                    } header: {
                        Text(group.day, format: .dateTime.weekday(.wide).month().day())
                    }
                }
            }
        }
        .readableListWidth()
        .navigationTitle("History")
    }

    /// The log by day, newest first.
    private var groupedByDay: [(day: Date, intakes: [Intake])] {
        let calendar = Calendar.current
        let groups = Dictionary(grouping: store.intakes) { calendar.startOfDay(for: $0.date) }
        return groups.keys.sorted(by: >).map { ($0, groups[$0] ?? []) }
    }
}

/// Days over the limit, days the water goal was met, and the usual last caffeine.
private struct WeekSummaryView: View {
    let summary: WeekSummary
    let settings: CaffeineSettings

    var body: some View {
        LabeledContent {
            Text("\(summary.daysOverLimit) of 7")
                .foregroundStyle(summary.daysOverLimit > 0 ? .red : .secondary)
        } label: {
            Label("Days Over Limit", systemImage: "exclamationmark.circle")
        }
        LabeledContent {
            Text("\(summary.daysWaterGoalMet) of 7")
        } label: {
            Label {
                Text("Water Goal Met")
            } icon: {
                Image(systemName: "drop.fill").foregroundStyle(GoSwiftPalette.water)
            }
        }
        if let minute = summary.typicalLastCaffeineMinute, let time = Self.time(minute) {
            LabeledContent {
                Text(time, format: .dateTime.hour().minute())
            } label: {
                Label {
                    Text("Usual Last Caffeine")
                } icon: {
                    Image(systemName: "cup.and.heat.waves.fill").foregroundStyle(GoSwiftPalette.caffeine)
                }
            }
        }
    }

    /// Today at `minute` past midnight, just for formatting the time.
    private static func time(_ minute: Int) -> Date? {
        Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: .now)
    }
}

private struct WeekChart: View {
    let days: [DayTotals]
    let metric: IntakeKind
    let unit: VolumeUnit
    /// The daily limit for caffeine, or the goal for water, in display units.
    let guide: Double

    var body: some View {
        Chart {
            ForEach(days) { day in
                let value = metric == .caffeine ? day.caffeineMg : unit.fromMilliliters(day.waterMl)
                BarMark(x: .value("Day", day.day, unit: .day), y: .value(metric == .caffeine ? "Caffeine" : "Water", value))
                    .foregroundStyle(barColor(value))
                    .cornerRadius(5)
            }
            RuleMark(y: .value("Guide", guide))
                .foregroundStyle(.secondary)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .annotation(position: .top, alignment: .leading) {
                    Text(metric == .caffeine ? "Limit" : "Goal")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) {
                AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
            }
        }
        .chartYAxis {
            AxisMarks { value in
                AxisGridLine()
                AxisValueLabel {
                    if let amount = value.as(Double.self) {
                        Text("\(Int(amount))")
                    }
                }
            }
        }
        .chartYAxisLabel(metric == .caffeine ? "mg" : unit.symbol)
    }

    private func barColor(_ value: Double) -> Color {
        if metric == .caffeine {
            return value > guide ? .red : GoSwiftPalette.caffeine
        }
        return GoSwiftPalette.water
    }
}

#Preview {
    NavigationStack { HistoryScreen() }
        .environment(FuelStore.preview())
}
