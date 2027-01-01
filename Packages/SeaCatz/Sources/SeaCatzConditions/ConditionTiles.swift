import SwiftUI
import SeaCatzModel
import SeaCatzData
import SeaCatzUI

/// One reading on the dashboard, with what it means and where it came from.
struct ConditionTile: Identifiable, Hashable {
    enum Kind: String {
        case wind, waves, swell, tide, current, water, weather, uv
    }

    enum Arrow: Hashable {
        case from(Double), toward(Double)
    }

    var kind: Kind
    var title: String
    var symbol: String
    /// Nil when the feed didn't supply this reading.
    var value: String?
    var detail: String
    var arrow: Arrow?
    var explanation: String
    var source: String

    var id: Kind { kind }

    static func tiles(for report: ConditionsReport, now: Date, units: UnitPreferences, clock: SpotClock) -> [ConditionTile] {
        let c = report.current
        let weatherSource = "Open-Meteo weather forecast"
        let marineSource = report.hasMarineData ? "Open-Meteo marine forecast" : "Open-Meteo marine forecast (no data for this spot)"
        var tiles: [ConditionTile] = []

        tiles.append(ConditionTile(
            kind: .wind, title: "Wind", symbol: "wind",
            value: c.windSpeed.map(units.speed),
            detail: [c.windGust.map { "Gusts \(units.speed($0))" }, c.windDirection.map { "from \(Compass.point($0))" }]
                .compactMap(\.self).joined(separator: ", "),
            arrow: c.windDirection.map(Arrow.from),
            explanation: "Average wind 10 m above the surface, with the strongest gusts expected. The arrow shows where the wind is blowing to; the direction is where it comes from.",
            source: weatherSource))

        tiles.append(ConditionTile(
            kind: .waves, title: "Waves", symbol: "water.waves",
            value: c.waveHeight.map(units.height),
            detail: [c.wavePeriod.map { "\(Int($0.rounded())) s period" }, c.waveDirection.map { "from \(Compass.point($0))" }]
                .compactMap(\.self).joined(separator: ", "),
            arrow: c.waveDirection.map(Arrow.from),
            explanation: "Significant wave height: roughly the average of the highest third of waves, combining swell and wind waves. Some waves will be bigger. A longer period means more powerful waves.",
            source: marineSource))

        tiles.append(ConditionTile(
            kind: .swell, title: "Swell", symbol: "water.waves.and.arrow.trianglehead.up",
            value: c.swellHeight.map(units.height),
            detail: [c.swellPeriod.map { "\(Int($0.rounded())) s period" }, c.swellDirection.map { "from \(Compass.point($0))" }]
                .compactMap(\.self).joined(separator: ", "),
            arrow: c.swellDirection.map(Arrow.from),
            explanation: "Swell is made by distant wind and arrives as longer, more regular waves. It's the part of the waves surfers usually care about.",
            source: marineSource))

        let tide = report.tide(at: now)
        tiles.append(ConditionTile(
            kind: .tide, title: "Tide", symbol: tide?.phase == .falling ? "arrow.down.to.line" : "arrow.up.to.line",
            value: tide.map { $0.phase.name },
            detail: tide.map { tide in
                [tide.nextHigh.map { "High \(clock.time($0.time))" }, tide.nextLow.map { "Low \(clock.time($0.time))" }]
                    .compactMap(\.self).joined(separator: ", ")
            } ?? "",
            explanation: "Sea level from a global ocean model, including tides. It's coarse near complex coastlines and can differ from your local tide table by tens of minutes. Use an official tide table for navigation.",
            source: marineSource))

        tiles.append(ConditionTile(
            kind: .current, title: "Current", symbol: "arrow.right.to.line",
            value: c.currentSpeed.map(units.speed),
            detail: c.currentDirection.map { "toward \(Compass.point($0))" } ?? "",
            arrow: c.currentDirection.map(Arrow.toward),
            explanation: "Surface ocean current from a global model, including tidal currents. Local currents, such as rips near a beach, aren't in the model. The arrow shows where the water is flowing to.",
            source: marineSource))

        tiles.append(ConditionTile(
            kind: .water, title: "Water", symbol: "thermometer.medium",
            value: c.waterTemperature.map(units.temperature),
            detail: "Sea surface",
            explanation: "Sea surface temperature from a global model. Water near the shore can be warmer or colder. SeaCatz has no water quality data; check local beach reports.",
            source: marineSource))

        tiles.append(ConditionTile(
            kind: .weather, title: "Weather", symbol: c.weatherCode.map { WeatherCode.symbol($0, isDay: c.isDay ?? true) } ?? "cloud.fill",
            value: c.airTemperature.map(units.temperature),
            detail: [c.weatherCode.map(WeatherCode.name), c.precipitationChance.map { "\(Int($0))% rain" }]
                .compactMap(\.self).joined(separator: ", "),
            explanation: "Air temperature 2 m above the ground, the weather right now and the chance of rain this hour. Thunderstorms always make the match poor.",
            source: weatherSource))

        tiles.append(ConditionTile(
            kind: .uv, title: "UV Index", symbol: "sun.max.fill",
            value: c.uvIndex.map { "\(Int($0.rounded()))" },
            detail: c.uvIndex.map(uvLevel) ?? "",
            explanation: "The strength of the sun's UV rays this hour. Water and sand reflect UV, so protect your skin even when it's cloudy.",
            source: weatherSource))

        return tiles
    }

    private static func uvLevel(_ uv: Double) -> String {
        switch uv {
        case ..<3: "Low"
        case ..<6: "Moderate"
        case ..<8: "High"
        case ..<11: "Very High"
        default: "Extreme"
        }
    }
}

struct ConditionTileView: View {
    let tile: ConditionTile

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(tile.title, systemImage: tile.symbol)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(SeaCatzPalette.sea)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(tile.value ?? "—")
                    .font(.title2.bold())
                    .foregroundStyle(tile.value == nil ? .secondary : .primary)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                if let arrow = tile.arrow {
                    arrowView(arrow)
                        .font(.body)
                        .foregroundStyle(SeaCatzPalette.sea)
                }
            }
            Text(tile.value == nil ? "Not available" : (tile.detail.isEmpty ? " " : tile.detail))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2, reservesSpace: true)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
        .contentShape(.rect(cornerRadius: 16))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tile.title), \(tile.value ?? "not available")\(tile.detail.isEmpty ? "" : ", \(tile.detail)")")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Shows where this reading comes from")
    }

    @ViewBuilder
    private func arrowView(_ arrow: ConditionTile.Arrow) -> some View {
        switch arrow {
        case .from(let degrees): FlowArrow(from: degrees)
        case .toward(let degrees): FlowArrow(toward: degrees)
        }
    }
}

/// What a reading means and where it came from.
struct ConditionDetailSheet: View {
    let tile: ConditionTile
    let report: ConditionsReport?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tile.value ?? "Not available")
                            .font(.largeTitle.bold())
                        if !tile.detail.isEmpty {
                            Text(tile.detail)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section("What It Means") {
                    Text(tile.explanation)
                }
                if let report {
                    let clock = SpotClock(report.timeZone)
                    Section("Where It Comes From") {
                        LabeledContent("Source", value: tile.source)
                        LabeledContent("For the hour of", value: clock.dayAndHour(report.current.time))
                        LabeledContent("Updated", value: "\(clock.weekday(report.fetchedAt)) \(clock.time(report.fetchedAt))")
                        LabeledContent("Forecast point") {
                            Text("\(report.gridLatitude.formatted(.number.precision(.fractionLength(2)))), \(report.gridLongitude.formatted(.number.precision(.fractionLength(2))))")
                        }
                    }
                }
                Section {
                    DataAttribution()
                }
            }
            .scrollContentBackground(.visible)
            .navigationTitle(tile.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color(.systemGroupedBackground))
    }
}
