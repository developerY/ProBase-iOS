import Foundation
import SeaCatzModel

/// Anything that can fetch a conditions report for a spot.
public protocol ConditionsProvider: Sendable {
    func report(for spot: Spot) async throws -> ConditionsReport
}

/// Why a report couldn't be fetched, in words a person can act on.
public enum ConditionsError: LocalizedError, Equatable {
    case offline
    case unavailable
    case unreadable

    public var errorDescription: String? {
        switch self {
        case .offline: "You're offline. Connect to the internet to get the latest conditions."
        case .unavailable: "The forecast service isn't answering right now. Try again in a few minutes."
        case .unreadable: "The forecast service sent data SeaCatz couldn't read. Try again later."
        }
    }
}

/// Fetches weather and marine forecasts from Open-Meteo (open-meteo.com).
///
/// Only the spot's coordinates are sent. Open-Meteo needs no account or key.
/// Weather and marine data come from two endpoints, fetched together. If only the marine
/// endpoint fails, the report still has wind and weather, and says marine data is missing.
public struct OpenMeteoClient: ConditionsProvider {
    private let session: URLSession
    private let now: @Sendable () -> Date

    public init(session: URLSession = .shared, now: @escaping @Sendable () -> Date = { .now }) {
        self.session = session
        self.now = now
    }

    public func report(for spot: Spot) async throws -> ConditionsReport {
        async let weatherData = fetch(Self.weatherURL(for: spot))
        async let marineData = fetch(Self.marineURL(for: spot))
        let weather = try await weatherData
        // Marine data is optional: inland and sheltered spots often have none.
        let marine = try? await marineData
        return try Self.decodeReport(spot: spot, weather: weather, marine: marine, fetchedAt: now())
    }

    private func fetch(_ url: URL) async throws -> Data {
        let data: Data, response: URLResponse
        do {
            (data, response) = try await session.data(from: url)
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains(error.code) {
            throw ConditionsError.offline
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw ConditionsError.unavailable
        }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw ConditionsError.unavailable
        }
        return data
    }

    // MARK: Requests

    static func weatherURL(for spot: Spot) -> URL {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = commonItems(spot) + [
            URLQueryItem(name: "wind_speed_unit", value: "ms"),
            URLQueryItem(name: "current", value: "temperature_2m,wind_speed_10m,wind_gusts_10m,wind_direction_10m,weather_code,precipitation,is_day"),
            URLQueryItem(name: "hourly", value: "temperature_2m,wind_speed_10m,wind_gusts_10m,wind_direction_10m,weather_code,precipitation_probability,uv_index,is_day"),
        ]
        return components.url!
    }

    static func marineURL(for spot: Spot) -> URL {
        var components = URLComponents(string: "https://marine-api.open-meteo.com/v1/marine")!
        components.queryItems = commonItems(spot) + [
            // Use the nearest sea grid cell, so coastal spots don't land on a land cell.
            URLQueryItem(name: "cell_selection", value: "sea"),
            URLQueryItem(name: "current", value: "wave_height,wave_period,wave_direction,swell_wave_height,swell_wave_period,swell_wave_direction,sea_surface_temperature,ocean_current_velocity,ocean_current_direction,sea_level_height_msl"),
            URLQueryItem(name: "hourly", value: "wave_height,wave_period,wave_direction,sea_level_height_msl,ocean_current_velocity"),
        ]
        return components.url!
    }

    private static func commonItems(_ spot: Spot) -> [URLQueryItem] {
        [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", spot.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", spot.longitude)),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "timeformat", value: "unixtime"),
            URLQueryItem(name: "forecast_days", value: "7"),
        ]
    }

    // MARK: Decoding

    static func decodeReport(spot: Spot, weather: Data, marine: Data?, fetchedAt: Date) throws -> ConditionsReport {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let forecast: WeatherResponse
        do {
            forecast = try decoder.decode(WeatherResponse.self, from: weather)
        } catch {
            throw ConditionsError.unreadable
        }
        let sea = marine.flatMap { try? decoder.decode(MarineResponse.self, from: $0) }

        // Marine hourly values, by time, to merge into the weather hours.
        var marineByTime: [Int: (wave: Double?, period: Double?, direction: Double?, level: Double?, current: Double?)] = [:]
        if let hourly = sea?.hourly {
            for (index, time) in hourly.time.enumerated() {
                marineByTime[time] = (hourly.waveHeight?[safe: index] ?? nil,
                                      hourly.wavePeriod?[safe: index] ?? nil,
                                      hourly.waveDirection?[safe: index] ?? nil,
                                      hourly.seaLevelHeightMsl?[safe: index] ?? nil,
                                      (hourly.oceanCurrentVelocity?[safe: index] ?? nil).map(kilometersPerHourToMetersPerSecond))
            }
        }

        let hourly: [Conditions] = forecast.hourly.map { h -> [Conditions] in
            h.time.enumerated().map { index, time -> Conditions in
                let m = marineByTime[time]
                return Conditions(
                    time: Date(timeIntervalSince1970: TimeInterval(time)),
                    windSpeed: h.windSpeed10m?[safe: index] ?? nil,
                    windGust: h.windGusts10m?[safe: index] ?? nil,
                    windDirection: h.windDirection10m?[safe: index] ?? nil,
                    airTemperature: h.temperature2m?[safe: index] ?? nil,
                    weatherCode: (h.weatherCode?[safe: index] ?? nil).map { Int($0) },
                    precipitationChance: h.precipitationProbability?[safe: index] ?? nil,
                    uvIndex: h.uvIndex?[safe: index] ?? nil,
                    waveHeight: m?.wave, wavePeriod: m?.period, waveDirection: m?.direction,
                    currentSpeed: m?.current, seaLevel: m?.level,
                    isDay: (h.isDay?[safe: index] ?? nil).map { $0 != 0 })
            }
        } ?? []

        let now = forecast.current
        let seaNow = sea?.current
        let current = Conditions(
            time: Date(timeIntervalSince1970: TimeInterval(now?.time ?? Int(fetchedAt.timeIntervalSince1970))),
            windSpeed: now?.windSpeed10m, windGust: now?.windGusts10m, windDirection: now?.windDirection10m,
            airTemperature: now?.temperature2m, weatherCode: now?.weatherCode.map { Int($0) },
            precipitation: now?.precipitation,
            precipitationChance: nearest(hourly, to: now?.time)?.precipitationChance,
            uvIndex: nearest(hourly, to: now?.time)?.uvIndex,
            waveHeight: seaNow?.waveHeight, wavePeriod: seaNow?.wavePeriod, waveDirection: seaNow?.waveDirection,
            swellHeight: seaNow?.swellWaveHeight, swellPeriod: seaNow?.swellWavePeriod, swellDirection: seaNow?.swellWaveDirection,
            waterTemperature: seaNow?.seaSurfaceTemperature,
            currentSpeed: seaNow?.oceanCurrentVelocity.map(kilometersPerHourToMetersPerSecond),
            currentDirection: seaNow?.oceanCurrentDirection,
            seaLevel: seaNow?.seaLevelHeightMsl,
            isDay: now?.isDay.map { $0 != 0 })

        let hasMarine = seaNow.map { $0.waveHeight != nil || $0.seaSurfaceTemperature != nil || $0.seaLevelHeightMsl != nil } ?? false
        return ConditionsReport(
            spot: spot, fetchedAt: fetchedAt, timeZoneID: forecast.timezone ?? TimeZone.current.identifier,
            current: current, hourly: hourly, hasMarineData: hasMarine,
            gridLatitude: forecast.latitude, gridLongitude: forecast.longitude)
    }

    /// Open-Meteo reports ocean currents in km/h.
    private static func kilometersPerHourToMetersPerSecond(_ kmh: Double) -> Double { kmh / 3.6 }

    private static func nearest(_ hourly: [Conditions], to time: Int?) -> Conditions? {
        guard let time else { return nil }
        let date = Date(timeIntervalSince1970: TimeInterval(time))
        return hourly.last { $0.time <= date }
    }
}

// MARK: - Open-Meteo responses

private struct WeatherResponse: Decodable {
    var latitude: Double
    var longitude: Double
    var timezone: String?
    var current: Current?
    var hourly: Hourly?

    struct Current: Decodable {
        var time: Int
        var temperature2m: Double?
        var windSpeed10m: Double?
        var windGusts10m: Double?
        var windDirection10m: Double?
        var weatherCode: Double?
        var precipitation: Double?
        var isDay: Double?

        enum CodingKeys: String, CodingKey {
            case time, precipitation, isDay
            case temperature2m = "temperature2M", windSpeed10m = "windSpeed10M", windGusts10m = "windGusts10M"
            case windDirection10m = "windDirection10M", weatherCode
        }
    }

    struct Hourly: Decodable {
        var time: [Int]
        var temperature2m: [Double?]?
        var windSpeed10m: [Double?]?
        var windGusts10m: [Double?]?
        var windDirection10m: [Double?]?
        var weatherCode: [Double?]?
        var precipitationProbability: [Double?]?
        var uvIndex: [Double?]?
        var isDay: [Double?]?

        enum CodingKeys: String, CodingKey {
            case time, weatherCode, precipitationProbability, uvIndex, isDay
            case temperature2m = "temperature2M", windSpeed10m = "windSpeed10M", windGusts10m = "windGusts10M"
            case windDirection10m = "windDirection10M"
        }
    }
}

private struct MarineResponse: Decodable {
    var current: Current?
    var hourly: Hourly?

    struct Current: Decodable {
        var waveHeight: Double?
        var wavePeriod: Double?
        var waveDirection: Double?
        var swellWaveHeight: Double?
        var swellWavePeriod: Double?
        var swellWaveDirection: Double?
        var seaSurfaceTemperature: Double?
        var oceanCurrentVelocity: Double?
        var oceanCurrentDirection: Double?
        var seaLevelHeightMsl: Double?
    }

    struct Hourly: Decodable {
        var time: [Int]
        var waveHeight: [Double?]?
        var wavePeriod: [Double?]?
        var waveDirection: [Double?]?
        var seaLevelHeightMsl: [Double?]?
        var oceanCurrentVelocity: [Double?]?
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
