import CoreLocation
import Foundation
import os
import SeaCatzModel
import WeatherKit

/// Gets official alerts for a spot.
public protocol AlertsProvider: Sendable {
    func alerts(for spot: Spot) async throws -> AlertStatus
    /// The attribution to show wherever alerts appear.
    func attribution() async -> AlertsAttribution
}

/// The Apple Weather mark and legal link, shown wherever alerts appear.
public struct AlertsAttribution: Hashable, Sendable {
    public var serviceName: String
    public var lightMarkURL: URL?
    public var darkMarkURL: URL?
    public var legalPageURL: URL

    /// Used until, or if, WeatherKit's own attribution can't be loaded.
    public static let fallback = AlertsAttribution(
        serviceName: "Apple Weather", lightMarkURL: nil, darkMarkURL: nil,
        legalPageURL: URL(string: "https://weatherkit.apple.com/legal-attribution.html")!)
}

/// Government weather alerts from Apple's WeatherKit. Only a spot's coordinates are sent.
///
/// WeatherKit has no marine forecasts, so SeaCatz uses it only for alerts. It needs the
/// WeatherKit capability on the app ID.
public struct WeatherKitAlerts: AlertsProvider {
    private static let logger = Logger(subsystem: "com.zoewave.probase.seacatz", category: "Alerts")

    public init() {}

    public func alerts(for spot: Spot) async throws -> AlertStatus {
        // About 10 meters, the same precision SeaCatz sends to Open-Meteo.
        func rounded(_ degrees: Double) -> Double { (degrees * 10_000).rounded() / 10_000 }
        let location = CLLocation(latitude: rounded(spot.latitude), longitude: rounded(spot.longitude))
        let (alerts, availability) = try await WeatherService.shared.weather(for: location, including: .alerts, .availability)
        switch availability.alertAvailability {
        case .available:
            let converted = (alerts ?? []).map { alert in
                OfficialAlert(summary: alert.summary, source: alert.source, region: alert.region,
                              severity: AlertSeverity(alert.severity), detailsURL: alert.detailsURL)
            }
            return .with(converted, checkedAt: .now)
        case .unsupported:
            return .unsupported
        case .temporarilyUnavailable, .unknown:
            return .unavailable
        @unknown default:
            return .unavailable
        }
    }

    public func attribution() async -> AlertsAttribution {
        do {
            let attribution = try await WeatherService.shared.attribution
            return AlertsAttribution(serviceName: attribution.serviceName, lightMarkURL: attribution.combinedMarkLightURL,
                                     darkMarkURL: attribution.combinedMarkDarkURL, legalPageURL: attribution.legalPageURL)
        } catch {
            Self.logger.notice("Couldn't load weather attribution: \(error.localizedDescription, privacy: .public)")
            return .fallback
        }
    }
}

extension AlertSeverity {
    init(_ severity: WeatherSeverity) {
        switch severity {
        case .minor: self = .minor
        case .moderate: self = .moderate
        case .severe: self = .severe
        case .extreme: self = .extreme
        default: self = .unknown
        }
    }
}

/// Sample alerts for previews and screenshots: none, unless `alert` is set.
public struct SampleAlertsProvider: AlertsProvider {
    var alert: OfficialAlert?
    /// Loads the real Apple Weather mark, for screenshots.
    var loadsAttribution: Bool

    public init(alert: OfficialAlert? = nil, loadsAttribution: Bool = false) {
        self.alert = alert
        self.loadsAttribution = loadsAttribution
    }

    public static let smallCraftAdvisory = OfficialAlert(
        summary: "Small Craft Advisory", source: "National Weather Service", region: "Coastal waters",
        severity: .moderate, detailsURL: URL(string: "https://www.weather.gov")!)

    public func alerts(for spot: Spot) async throws -> AlertStatus {
        .with(alert.map { [$0] } ?? [], checkedAt: .now)
    }

    public func attribution() async -> AlertsAttribution {
        loadsAttribution ? await WeatherKitAlerts().attribution() : .fallback
    }
}
