import Foundation

/// How wind and current speeds are shown. Values are always stored in meters per second.
public enum SpeedUnit: String, CaseIterable, Codable, Sendable, Identifiable {
    case knots, metersPerSecond, kilometersPerHour, milesPerHour

    public var id: String { rawValue }

    /// Short label shown after a number, such as "kn".
    public var symbol: String {
        switch self {
        case .knots: "kn"
        case .metersPerSecond: "m/s"
        case .kilometersPerHour: "km/h"
        case .milesPerHour: "mph"
        }
    }

    public var name: String {
        switch self {
        case .knots: "Knots"
        case .metersPerSecond: "Meters per Second"
        case .kilometersPerHour: "Kilometers per Hour"
        case .milesPerHour: "Miles per Hour"
        }
    }

    /// Converts meters per second into this unit.
    public func value(fromMetersPerSecond ms: Double) -> Double {
        switch self {
        case .knots: ms * 1.943_844
        case .metersPerSecond: ms
        case .kilometersPerHour: ms * 3.6
        case .milesPerHour: ms * 2.236_936
        }
    }
}

/// How wave heights and tide levels are shown. Values are always stored in meters.
public enum HeightUnit: String, CaseIterable, Codable, Sendable, Identifiable {
    case meters, feet

    public var id: String { rawValue }
    public var symbol: String { self == .meters ? "m" : "ft" }
    public var name: String { self == .meters ? "Meters" : "Feet" }

    public func value(fromMeters m: Double) -> Double {
        self == .meters ? m : m * 3.280_84
    }
}

/// How air and water temperatures are shown. Values are always stored in degrees Celsius.
public enum TemperatureUnit: String, CaseIterable, Codable, Sendable, Identifiable {
    case celsius, fahrenheit

    public var id: String { rawValue }
    public var symbol: String { self == .celsius ? "°C" : "°F" }
    public var name: String { self == .celsius ? "Celsius" : "Fahrenheit" }

    public func value(fromCelsius c: Double) -> Double {
        self == .celsius ? c : c * 9 / 5 + 32
    }
}

/// The person's chosen units, used to format every reading.
public struct UnitPreferences: Hashable, Sendable {
    public var speed: SpeedUnit
    public var height: HeightUnit
    public var temperature: TemperatureUnit

    public init(speed: SpeedUnit = .knots, height: HeightUnit = .meters, temperature: TemperatureUnit = .celsius) {
        self.speed = speed
        self.height = height
        self.temperature = temperature
    }

    /// "14 kn". Speeds under 10 in m/s keep one decimal, since a single m/s matters on the water.
    public func speed(_ ms: Double) -> String {
        let value = speed.value(fromMetersPerSecond: ms)
        let digits = speed == .metersPerSecond ? 1 : 0
        return "\(value.formatted(.number.precision(.fractionLength(digits)))) \(speed.symbol)"
    }

    /// Just the number, in the chosen speed unit, for charts.
    public func speedValue(_ ms: Double) -> Double {
        speed.value(fromMetersPerSecond: ms)
    }

    /// "1.2 m" or "3.9 ft".
    public func height(_ meters: Double) -> String {
        let value = height.value(fromMeters: meters)
        return "\(value.formatted(.number.precision(.fractionLength(1)))) \(height.symbol)"
    }

    public func heightValue(_ meters: Double) -> Double {
        height.value(fromMeters: meters)
    }

    /// "18°C".
    public func temperature(_ celsius: Double) -> String {
        let value = temperature.value(fromCelsius: celsius)
        return "\(Int(value.rounded()))\(temperature.symbol)"
    }

    /// "1.9–3.4 kn" for a range stored in m/s.
    public func speedRange(_ range: ClosedRange<Double>) -> String {
        let low = speed.value(fromMetersPerSecond: range.lowerBound)
        let high = speed.value(fromMetersPerSecond: range.upperBound)
        let digits = speed == .metersPerSecond ? 1 : 0
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(digits))
        return "\(low.formatted(style))–\(high.formatted(style)) \(speed.symbol)"
    }
}

/// Compass directions for degrees.
public enum Compass {
    private static let points = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
                                 "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]

    /// "WSW" for 247°.
    public static func point(_ degrees: Double) -> String {
        let normalized = (degrees.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        return points[Int((normalized / 22.5).rounded()) % 16]
    }
}
