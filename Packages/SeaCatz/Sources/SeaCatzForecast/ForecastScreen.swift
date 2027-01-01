import Charts
import SwiftUI
import SeaCatzModel
import SeaCatzData
import SeaCatzUI

/// How far ahead the forecast looks.
enum Horizon: Int, CaseIterable, Identifiable {
    case day = 24, threeDays = 72, week = 168

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .day: "24 Hours"
        case .threeDays: "3 Days"
        case .week: "7 Days"
        }
    }

    /// Hours between timeline rows.
    var step: Int {
        switch self {
        case .day: 1
        case .threeDays: 3
        case .week: 6
        }
    }
}

/// Wind, waves and tide over the next day, three days or week, with the sport match for each hour.
public struct ForecastScreen: View {
    @Environment(SpotStore.self) private var store
    @AppStorage(SeaCatzSettingsKeys.sport) private var sport = Sport.wingFoiling
    @State private var horizon = Horizon.day
    private let units = Units()

    public init() {}

    public var body: some View {
        Group {
            if let report = store.selectedReport {
                content(report)
            } else {
                ReportUnavailable()
            }
        }
        .navigationTitle("Forecast")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { SpotMenu() }
        }
        .task(id: store.selectedID) { await store.refresh() }
    }

    private func content(_ report: ConditionsReport) -> some View {
        let now = Date.now
        let hours = report.upcoming(hours: horizon.rawValue, from: now)
        let assessor = Assessor()
        let matches = hours.map { (hour: $0, match: assessor.match($0, for: sport)) }
        let clock = SpotClock(report.timeZone)
        let rules = assessor.ruleBook.rules(for: sport)
        return List {
            Section {
                Picker("Forecast Length", selection: $horizon) {
                    ForEach(Horizon.allCases) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                MatchStrip(hours: matches)
                    .frame(height: 28)
                MatchLegend()
            } header: {
                HStack {
                    Text("\(sport.name) Match")
                    Spacer()
                    Menu {
                        Picker("Sport", selection: $sport) {
                            ForEach(Sport.allCases) { Label($0.name, systemImage: $0.symbol).tag($0) }
                        }
                    } label: {
                        Text("Change")
                            .font(.subheadline)
                    }
                    .textCase(nil)
                }
            } footer: {
                if rules == nil {
                    Text("There are no reviewed rules for \(sport.phrase) yet, so hours aren't matched.")
                }
            }

            Section {
                WindChart(hours: hours, clock: clock, rules: rules, units: units.preferences)
                    .frame(height: 200)
            } header: {
                Text("Wind (\(units.preferences.speed.symbol))")
            } footer: {
                Text(rules.map { "The line is average wind and the shading reaches the gusts. The green band is the preferred \(units.preferences.speedRange($0.preferredWind)) for \(sport.phrase)." }
                     ?? "The line is average wind and the shading reaches the gusts.")
            }

            if report.hasMarineData {
                Section {
                    WaveChart(hours: hours, clock: clock, rules: rules, units: units.preferences)
                        .frame(height: 170)
                } header: {
                    Text("Waves (\(units.preferences.height.symbol))")
                } footer: {
                    if let rules {
                        Text("The dashed line is \(units.preferences.height(rules.maxAcceptableWave)), where waves get too big for \(sport.phrase).")
                    }
                }
                Section {
                    TideChart(hours: hours, clock: clock, now: now, units: units.preferences)
                        .frame(height: 150)
                } header: {
                    Text("Tide (\(units.preferences.height.symbol))")
                } footer: {
                    Text("Sea level from a global model. Use an official tide table for navigation.")
                }
            } else {
                Section {
                    Label("There's no wave, tide or current forecast for this spot. It may be inland or sheltered.", systemImage: "water.waves.slash")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Hour by Hour") {
                ForEach(Array(matches.enumerated()).filter { $0.offset % horizon.step == 0 }, id: \.element.hour.time) { _, item in
                    HourRow(hour: item.hour, match: item.match, clock: clock, units: units.preferences, showsDay: horizon != .day)
                }
            }

            Section {
                DataAttribution()
            }
        }
        .readableListWidth()
        .refreshable { await store.refresh(force: true) }
    }
}

// MARK: - Charts

/// A colored bar per hour showing the match.
private struct MatchStrip: View {
    let hours: [(hour: Conditions, match: Match)]

    var body: some View {
        Chart(hours, id: \.hour.time) { item in
            RectangleMark(
                xStart: .value("Time", item.hour.time),
                // A little overlap hides hairline seams between hours.
                xEnd: .value("Time", item.hour.time.addingTimeInterval(3660)),
                yStart: .value("Bottom", 0), yEnd: .value("Top", 1))
            .foregroundStyle(SeaCatzPalette.color(for: item.match).opacity(item.match.isRated ? 1 : 0.3))
        }
        .chartYScale(domain: 0...1)
        .chartYAxis(.hidden)
        .chartXAxis(.hidden)
        .clipShape(.rect(cornerRadius: 6))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
    }

    private var summary: String {
        let good = hours.filter { $0.match == .good }.count
        return "\(good) of \(hours.count) hours are a good match"
    }
}

private struct MatchLegend: View {
    var body: some View {
        HStack(spacing: 14) {
            ForEach([Match.good, .mixed, .poor], id: \.self) { match in
                HStack(spacing: 4) {
                    Circle().fill(SeaCatzPalette.color(for: match)).frame(width: 8, height: 8)
                    Text(match.name)
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }
}

private struct WindChart: View {
    let hours: [Conditions]
    let clock: SpotClock
    let rules: SportRules?
    let units: UnitPreferences

    var body: some View {
        Chart {
            if let rules, let first = hours.first, let last = hours.last {
                RectangleMark(
                    xStart: .value("Start", first.time), xEnd: .value("End", last.time),
                    yStart: .value("Low", units.speedValue(rules.preferredWind.lowerBound)),
                    yEnd: .value("High", units.speedValue(rules.preferredWind.upperBound)))
                .foregroundStyle(SeaCatzPalette.good.opacity(0.14))
            }
            ForEach(hours, id: \.time) { hour in
                if let wind = hour.windSpeed {
                    AreaMark(
                        x: .value("Time", hour.time),
                        yStart: .value("Wind", units.speedValue(wind)),
                        yEnd: .value("Gust", units.speedValue(hour.windGust ?? wind)))
                    .foregroundStyle(SeaCatzPalette.sea.opacity(0.25))
                    .interpolationMethod(.monotone)
                    LineMark(x: .value("Time", hour.time), y: .value("Wind", units.speedValue(wind)))
                        .foregroundStyle(SeaCatzPalette.sea)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                        .interpolationMethod(.monotone)
                }
            }
        }
        .chartXAxis { timeAxis(hours, clock: clock) }
    }
}

private struct WaveChart: View {
    let hours: [Conditions]
    let clock: SpotClock
    let rules: SportRules?
    let units: UnitPreferences

    var body: some View {
        Chart {
            ForEach(hours, id: \.time) { hour in
                if let wave = hour.waveHeight {
                    AreaMark(x: .value("Time", hour.time), y: .value("Waves", units.heightValue(wave)))
                        .foregroundStyle(LinearGradient(colors: [SeaCatzPalette.sea.opacity(0.5), SeaCatzPalette.sea.opacity(0.08)],
                                                        startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Time", hour.time), y: .value("Waves", units.heightValue(wave)))
                        .foregroundStyle(SeaCatzPalette.sea)
                        .interpolationMethod(.monotone)
                }
            }
            if let rules {
                RuleMark(y: .value("Too big", units.heightValue(rules.maxAcceptableWave)))
                    .foregroundStyle(SeaCatzPalette.poor)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
        }
        .chartXAxis { timeAxis(hours, clock: clock) }
    }
}

private struct TideChart: View {
    let hours: [Conditions]
    let clock: SpotClock
    let now: Date
    let units: UnitPreferences

    var body: some View {
        Chart {
            ForEach(hours, id: \.time) { hour in
                if let level = hour.seaLevel {
                    LineMark(x: .value("Time", hour.time), y: .value("Sea level", units.heightValue(level)))
                        .foregroundStyle(SeaCatzPalette.sea)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                        .interpolationMethod(.catmullRom)
                }
            }
            RuleMark(x: .value("Now", now))
                .foregroundStyle(.secondary)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                .annotation(position: .top, alignment: .leading) {
                    Text("Now").font(.caption2).foregroundStyle(.secondary)
                }
        }
        .chartXAxis { timeAxis(hours, clock: clock) }
    }
}

/// Hour labels for a day, weekday labels for longer forecasts, in the spot's time zone.
@AxisContentBuilder
private func timeAxis(_ hours: [Conditions], clock: SpotClock) -> some AxisContent {
    if hours.count <= 30 {
        AxisMarks(values: .stride(by: .hour, count: 6)) { value in
            AxisGridLine()
            AxisValueLabel {
                if let date = value.as(Date.self) { Text(clock.hour(date)) }
            }
        }
    } else {
        AxisMarks(values: .stride(by: .day)) { value in
            AxisGridLine()
            AxisValueLabel {
                if let date = value.as(Date.self) { Text(clock.weekday(date)) }
            }
        }
    }
}

// MARK: - Timeline

private struct HourRow: View {
    let hour: Conditions
    let match: Match
    let clock: SpotClock
    let units: UnitPreferences
    let showsDay: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(showsDay ? clock.dayAndHour(hour.time) : clock.hour(hour.time))
                .font(.subheadline.monospacedDigit())
                .frame(width: showsDay ? 78 : 52, alignment: .leading)
            Image(systemName: SeaCatzPalette.symbol(for: match))
                .foregroundStyle(SeaCatzPalette.color(for: match))
                .accessibilityLabel(match.name)
            if let code = hour.weatherCode {
                Image(systemName: WeatherCode.symbol(code, isDay: hour.isDay ?? true))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(SeaCatzPalette.sea)
                    .frame(width: 24)
                    .accessibilityLabel(WeatherCode.name(code))
            }
            Spacer()
            if let wind = hour.windSpeed {
                HStack(spacing: 4) {
                    Group {
                        if let direction = hour.windDirection {
                            FlowArrow(from: direction)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(SeaCatzPalette.sea)
                    .frame(width: 14)
                    Text(units.speed(wind))
                        .frame(minWidth: 52, alignment: .trailing)
                    if let gust = hour.windGust {
                        Text("(\(Int(units.speedValue(gust).rounded())))")
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 32, alignment: .leading)
                            .accessibilityLabel("gusts \(units.speed(gust))")
                    }
                }
                .font(.subheadline.monospacedDigit())
            }
            if let wave = hour.waveHeight {
                Text(units.height(wave))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 52, alignment: .trailing)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
