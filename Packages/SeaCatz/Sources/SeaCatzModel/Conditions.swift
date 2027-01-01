import Foundation

/// A place on the coast to check.
public struct Spot: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    /// Region or country, such as "Cádiz, Spain".
    public var region: String
    public var latitude: Double
    public var longitude: Double

    public init(id: UUID = UUID(), name: String, region: String = "", latitude: Double, longitude: Double) {
        self.id = id
        self.name = name
        self.region = region
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// Conditions at one moment. Every reading is optional, because a feed can leave any of them out.
/// Speeds are in m/s, heights in meters and temperatures in °C. Directions are degrees:
/// wind and waves *from*, current *toward*.
public struct Conditions: Codable, Hashable, Sendable {
    public var time: Date
    public var windSpeed: Double?
    public var windGust: Double?
    public var windDirection: Double?
    public var airTemperature: Double?
    public var weatherCode: Int?
    /// False between sunset and sunrise. Nil when unknown.
    public var isDay: Bool?
    public var precipitation: Double?
    /// Percent chance, 0–100.
    public var precipitationChance: Double?
    public var uvIndex: Double?
    public var waveHeight: Double?
    public var wavePeriod: Double?
    public var waveDirection: Double?
    public var swellHeight: Double?
    public var swellPeriod: Double?
    public var swellDirection: Double?
    public var waterTemperature: Double?
    public var currentSpeed: Double?
    public var currentDirection: Double?
    /// Sea level relative to mean sea level, including tides.
    public var seaLevel: Double?

    public init(
        time: Date, windSpeed: Double? = nil, windGust: Double? = nil, windDirection: Double? = nil,
        airTemperature: Double? = nil, weatherCode: Int? = nil, precipitation: Double? = nil,
        precipitationChance: Double? = nil, uvIndex: Double? = nil,
        waveHeight: Double? = nil, wavePeriod: Double? = nil, waveDirection: Double? = nil,
        swellHeight: Double? = nil, swellPeriod: Double? = nil, swellDirection: Double? = nil,
        waterTemperature: Double? = nil, currentSpeed: Double? = nil, currentDirection: Double? = nil,
        seaLevel: Double? = nil, isDay: Bool? = nil
    ) {
        self.time = time
        self.isDay = isDay
        self.windSpeed = windSpeed
        self.windGust = windGust
        self.windDirection = windDirection
        self.airTemperature = airTemperature
        self.weatherCode = weatherCode
        self.precipitation = precipitation
        self.precipitationChance = precipitationChance
        self.uvIndex = uvIndex
        self.waveHeight = waveHeight
        self.wavePeriod = wavePeriod
        self.waveDirection = waveDirection
        self.swellHeight = swellHeight
        self.swellPeriod = swellPeriod
        self.swellDirection = swellDirection
        self.waterTemperature = waterTemperature
        self.currentSpeed = currentSpeed
        self.currentDirection = currentDirection
        self.seaLevel = seaLevel
    }

    /// Thunderstorm weather codes (95–99) mean lightning risk.
    public var hasStormRisk: Bool {
        guard let weatherCode else { return false }
        return weatherCode >= 95
    }
}

/// Everything SeaCatz knows about a spot: conditions now and an hourly forecast.
public struct ConditionsReport: Codable, Hashable, Sendable {
    public var spot: Spot
    /// When SeaCatz received this report.
    public var fetchedAt: Date
    /// The spot's time zone, such as "Europe/Madrid".
    public var timeZoneID: String
    public var current: Conditions
    /// Hourly forecast, oldest first.
    public var hourly: [Conditions]
    /// Whether the marine feed (waves, water, currents and tide) answered. Inland or sheltered
    /// spots can have weather but no marine data.
    public var hasMarineData: Bool
    /// The grid point the forecast actually describes, which can be a few kilometers away.
    public var gridLatitude: Double
    public var gridLongitude: Double

    public init(
        spot: Spot, fetchedAt: Date, timeZoneID: String, current: Conditions, hourly: [Conditions],
        hasMarineData: Bool, gridLatitude: Double, gridLongitude: Double
    ) {
        self.spot = spot
        self.fetchedAt = fetchedAt
        self.timeZoneID = timeZoneID
        self.current = current
        self.hourly = hourly
        self.hasMarineData = hasMarineData
        self.gridLatitude = gridLatitude
        self.gridLongitude = gridLongitude
    }

    public var timeZone: TimeZone {
        TimeZone(identifier: timeZoneID) ?? .current
    }

    /// Forecast hours from the start of the current hour up to `hours` ahead.
    public func upcoming(hours: Int, from now: Date) -> [Conditions] {
        let start = now.addingTimeInterval(-3600)
        let end = now.addingTimeInterval(Double(hours) * 3600)
        return hourly.filter { $0.time > start && $0.time < end }
    }

    /// True when the report is old enough that it's worth getting a new one.
    public func isStale(at now: Date, after interval: TimeInterval = 20 * 60) -> Bool {
        now.timeIntervalSince(fetchedAt) > interval
    }

    /// Kilometers between the spot and the forecast grid point.
    public var gridDistanceKilometers: Double {
        let r = 6371.0
        let lat1 = spot.latitude * .pi / 180, lat2 = gridLatitude * .pi / 180
        let dLat = lat2 - lat1
        let dLon = (gridLongitude - spot.longitude) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * atan2(sqrt(a), sqrt(1 - a))
    }

    /// The tide right now, worked out from the hourly sea level.
    public func tide(at now: Date) -> Tide? {
        Tide(levels: hourly.compactMap { hour in hour.seaLevel.map { (hour.time, $0) } }, now: now)
    }
}

/// Rising or falling water, with the next high and low.
public struct Tide: Hashable, Sendable {
    public enum Phase: String, Sendable {
        case rising, falling

        public var name: String { self == .rising ? "Rising" : "Falling" }
    }

    public struct Turn: Hashable, Sendable {
        public var time: Date
        public var level: Double
    }

    public var phase: Phase
    public var level: Double
    public var nextHigh: Turn?
    public var nextLow: Turn?

    /// Works out the tide from hourly sea levels. Needs readings on both sides of `now`.
    public init?(levels: [(Date, Double)], now: Date) {
        let sorted = levels.sorted { $0.0 < $1.0 }
        guard let after = sorted.firstIndex(where: { $0.0 > now }), after > 0 else { return nil }
        let before = sorted[after - 1], next = sorted[after]
        // Sea level now, between the two hourly readings.
        let span = next.0.timeIntervalSince(before.0)
        let fraction = span > 0 ? now.timeIntervalSince(before.0) / span : 0
        level = before.1 + (next.1 - before.1) * fraction
        phase = next.1 >= before.1 ? .rising : .falling

        // Turning points after now: an hour higher (or lower) than both neighbors.
        var high: Turn?, low: Turn?
        for index in max(after, 1)..<max(after, sorted.count - 1) {
            let previous = sorted[index - 1].1, value = sorted[index].1, following = sorted[index + 1].1
            if high == nil, value >= previous, value > following { high = Turn(time: sorted[index].0, level: value) }
            if low == nil, value <= previous, value < following { low = Turn(time: sorted[index].0, level: value) }
            if high != nil, low != nil { break }
        }
        nextHigh = high
        nextLow = low
    }
}
