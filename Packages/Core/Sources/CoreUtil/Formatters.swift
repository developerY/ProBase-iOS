import Foundation

/// Measurement system chosen by the user.
public enum UnitSystem: String, CaseIterable, Codable, Sendable, Identifiable {
    case metric
    case imperial

    public var id: String { rawValue }
}

/// Locale-aware formatting for ride and session values.
public enum Formatters {
    /// Formats a distance given in meters, e.g. "12.3 km" or "7.6 mi".
    public static func distance(meters: Double, units: UnitSystem, locale: Locale = .current) -> String {
        let measurement = Measurement(value: meters, unit: UnitLength.meters)
            .converted(to: units == .metric ? .kilometers : .miles)
        return measurement.formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1)))
                .locale(locale)
        )
    }

    /// Formats an elevation or climb given in meters, e.g. "180 m" or "591 ft".
    public static func elevation(meters: Double, units: UnitSystem, locale: Locale = .current) -> String {
        let measurement = Measurement(value: meters, unit: UnitLength.meters)
            .converted(to: units == .metric ? .meters : .feet)
        return measurement.formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0)))
                .locale(locale)
        )
    }

    /// Formats a speed given in meters per second, e.g. "24 km/h" or "15 mph".
    public static func speed(metersPerSecond: Double, units: UnitSystem, locale: Locale = .current) -> String {
        let measurement = Measurement(value: metersPerSecond, unit: UnitSpeed.metersPerSecond)
            .converted(to: units == .metric ? .kilometersPerHour : .milesPerHour)
        return measurement.formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0)))
                .locale(locale)
        )
    }

    /// Formats a duration as "1:02:03" or "2:03".
    public static func duration(_ duration: Duration) -> String {
        let pattern: Duration.TimeFormatStyle.Pattern =
            duration >= .seconds(3600) ? .hourMinuteSecond : .minuteSecond
        return duration.formatted(.time(pattern: pattern))
    }
}
