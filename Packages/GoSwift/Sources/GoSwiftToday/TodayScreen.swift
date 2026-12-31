import Charts
import SwiftUI
import GoSwiftModel
import GoSwiftData
import GoSwiftUI

/// Caffeine on board now and when you'll be sleep-ready, today's water, and today's log.
public struct TodayScreen: View {
    @Environment(FuelStore.self) private var store
    @AppStorage(GoSwiftSettingsKeys.waterGoalMl) private var waterGoalMl = 2000.0
    @AppStorage(GoSwiftSettingsKeys.volumeUnit) private var unitRaw = VolumeUnit.localeDefault.rawValue
    private let preferences = CaffeinePreferences()

    public init() {}

    private var unit: VolumeUnit { VolumeUnit(rawValue: unitRaw) ?? .milliliters }

    public var body: some View {
        // Redraw each minute so the estimate keeps falling while the screen is open.
        TimelineView(.everyMinute) { context in
            // The timeline date is the start of the minute, earlier than a drink logged just now,
            // so use the current time when the view redraws for a new drink.
            let now = max(context.date, .now)
            let settings = preferences.settings
            let today = store.intakes(on: now)
            List {
                Section {
                    CaffeineCard(intakes: store.intakes, now: now, settings: settings)
                        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                }
                Section {
                    WaterCard(totalMl: DayTotals(day: now, intakes: store.intakes).waterMl, goalMl: unit.snappedGoalMl(waterGoalMl), unit: unit)
                }
                Section {
                    if today.isEmpty {
                        Text("Nothing logged yet today. Use the buttons below to log a drink.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(today) { intake in
                            IntakeRow(intake)
                        }
                        .onDelete { offsets in
                            for index in offsets { store.delete(today[index]) }
                        }
                    }
                } header: {
                    Text("Today's Log")
                }
                Section {
                    Text("GoSwift estimates caffeine with a simple half-life model. It's a general wellness guide, not medical advice; people differ a lot.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .readableListWidth()
        .navigationTitle("Today")
    }
}

/// Caffeine on board, sleep-ready time, a chart of the last and next 12 hours, and today's total.
private struct CaffeineCard: View {
    let intakes: [Intake]
    let now: Date
    let settings: CaffeineSettings

    var body: some View {
        let onBoard = Caffeine.onBoard(intakes, at: now, halfLife: settings.halfLife)
        let ready = Caffeine.sleepReady(intakes, at: now, settings: settings)
        let todayTotal = DayTotals(day: now, intakes: intakes).caffeineMg
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Caffeine on Board")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(milligrams(onBoard))
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .foregroundStyle(GoSwiftPalette.caffeine)
                        .contentTransition(.numericText())
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Sleep-Ready")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Group {
                        if let ready {
                            Text(ready, format: .dateTime.hour().minute())
                        } else {
                            Text("Now")
                        }
                    }
                    .font(.title2.bold())
                }
            }
            .accessibilityElement(children: .combine)

            CaffeineChart(intakes: intakes, now: now, settings: settings)
                .frame(height: 160)

            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: min(todayTotal, settings.dailyLimitMg), total: settings.dailyLimitMg)
                    .tint(todayTotal > settings.dailyLimitMg ? .red : GoSwiftPalette.caffeine)
                HStack {
                    Text("\(milligrams(todayTotal)) today")
                    Spacer()
                    Text("Limit \(milligrams(settings.dailyLimitMg))")
                }
                .font(.footnote)
                .foregroundStyle(todayTotal > settings.dailyLimitMg ? .red : .secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

private struct CaffeineChart: View {
    let intakes: [Intake]
    let now: Date
    let settings: CaffeineSettings

    var body: some View {
        let start = now.addingTimeInterval(-12 * 3600)
        let end = now.addingTimeInterval(12 * 3600)
        let points = Caffeine.curve(intakes, from: start, to: end, halfLife: settings.halfLife)
        Chart {
            ForEach(points, id: \.date) { point in
                AreaMark(x: .value("Time", point.date), y: .value("Caffeine", point.mg))
                    .foregroundStyle(GoSwiftPalette.caffeine.opacity(point.date <= now ? 0.35 : 0.15).gradient)
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Time", point.date), y: .value("Caffeine", point.mg))
                    .foregroundStyle(GoSwiftPalette.caffeine)
                    .interpolationMethod(.monotone)
            }
            RuleMark(y: .value("Sleep threshold", settings.sleepThresholdMg))
                .foregroundStyle(.secondary)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .annotation(position: .top, alignment: .leading) {
                    Text("Sleep").font(.caption2).foregroundStyle(.secondary)
                }
            RuleMark(x: .value("Now", now))
                .foregroundStyle(.primary.opacity(0.5))
                .annotation(position: .top) {
                    Text("Now").font(.caption2.weight(.semibold))
                }
        }
        .chartXScale(domain: start...end)
        .chartYScale(domain: 0...max(100, (points.map(\.mg).max() ?? 0) * 1.15))
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 6)) {
                AxisGridLine()
                AxisValueLabel(format: .dateTime.hour())
            }
        }
        .accessibilityLabel(Text("Caffeine over the last and next 12 hours"))
    }
}

/// Water so far today against the goal, as a ring.
private struct WaterCard: View {
    let totalMl: Double
    let goalMl: Double
    let unit: VolumeUnit

    var body: some View {
        let progress = goalMl > 0 ? totalMl / goalMl : 0
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(GoSwiftPalette.water.opacity(0.2), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: min(progress, 1))
                    .stroke(GoSwiftPalette.water, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: progress >= 1 ? "checkmark" : "drop.fill")
                    .font(.title3.bold())
                    .foregroundStyle(GoSwiftPalette.water)
            }
            .frame(width: 64, height: 64)
            .animation(.snappy, value: progress)
            VStack(alignment: .leading, spacing: 2) {
                Text("Water")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(unit.format(totalMl))
                    .font(.title2.bold())
                Text(progress >= 1 ? String(localized: "Goal reached") : String(localized: "of \(unit.format(goalMl))"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack { TodayScreen() }
        .environment(FuelStore.preview())
}
