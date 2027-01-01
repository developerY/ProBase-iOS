import SwiftUI
import UIKit
import SeaCatzModel
import SeaCatzData

public enum SeaCatzPalette {
    /// Deep sea teal for filled buttons with white text, in light and dark mode.
    public static let button = Color(red: 0.03, green: 0.43, blue: 0.47) // #086E78
    /// Teal for text and symbols, readable on white and on black.
    public static let sea = Color(uiColor: dynamicColor(
        light: UIColor(red: 0.03, green: 0.43, blue: 0.47, alpha: 1),   // #086E78
        dark: UIColor(red: 0.35, green: 0.88, blue: 0.86, alpha: 1)))   // #59E0DB
    public static let good = Color(uiColor: dynamicColor(
        light: UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1),   // #14803D
        dark: UIColor(red: 0.42, green: 0.87, blue: 0.56, alpha: 1)))   // #6BDE8F
    public static let mixed = Color(uiColor: dynamicColor(
        light: UIColor(red: 0.66, green: 0.36, blue: 0.0, alpha: 1),    // #A85C00
        dark: UIColor(red: 0.99, green: 0.76, blue: 0.33, alpha: 1)))   // #FCC254
    public static let poor = Color(uiColor: dynamicColor(
        light: UIColor(red: 0.75, green: 0.15, blue: 0.18, alpha: 1),   // #BF262E
        dark: UIColor(red: 1.0, green: 0.52, blue: 0.52, alpha: 1)))    // #FF8585
    public static let unknown = Color.secondary

    public static func color(for match: Match) -> Color {
        switch match {
        case .good: good
        case .mixed: mixed
        case .poor: poor
        case .notEnoughData, .noRules: unknown
        }
    }

    public static func color(for rating: Rating) -> Color {
        switch rating {
        case .preferred: good
        case .fine: sea
        case .watch: mixed
        case .limiting: poor
        case .missing: unknown
        }
    }

    public static func symbol(for match: Match) -> String {
        switch match {
        case .good: "checkmark.circle.fill"
        case .mixed: "circle.lefthalf.filled"
        case .poor: "xmark.octagon.fill"
        case .notEnoughData: "questionmark.circle.fill"
        case .noRules: "slash.circle"
        }
    }

    public static func symbol(for rating: Rating) -> String {
        switch rating {
        case .preferred: "checkmark.circle.fill"
        case .fine: "circle.fill"
        case .watch: "exclamationmark.triangle.fill"
        case .limiting: "xmark.octagon.fill"
        case .missing: "questionmark.circle"
        }
    }
}

/// A color that switches between light and dark values.
///
/// The UI modules default to the main actor, but UIKit can ask for the color from SwiftUI's
/// render thread. Building the provider in a `nonisolated` function keeps it free of main-actor
/// checks, which would otherwise crash the app.
private nonisolated func dynamicColor(light: UIColor, dark: UIColor) -> UIColor {
    UIColor { traits in traits.userInterfaceStyle == .dark ? dark : light }
}

/// The person's chosen units.
public struct Units: DynamicProperty {
    @AppStorage(SeaCatzSettingsKeys.speedUnit) private var speed = SpeedUnit.knots
    @AppStorage(SeaCatzSettingsKeys.heightUnit) private var height = HeightUnit.meters
    @AppStorage(SeaCatzSettingsKeys.temperatureUnit) private var temperature = TemperatureUnit.celsius

    public init() {}

    public var preferences: UnitPreferences {
        UnitPreferences(speed: speed, height: height, temperature: temperature)
    }
}

extension View {
    /// Keeps content a comfortable width on iPad instead of stretching edge to edge.
    public func readableListWidth() -> some View {
        modifier(ReadableListWidth())
    }
}

private struct ReadableListWidth: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        if sizeClass == .regular {
            content.contentMargins(.horizontal, 120, for: .scrollContent)
        } else {
            // Keep the system's usual list insets on iPhone.
            content
        }
    }
}

/// Times and days in the spot's own time zone, so a trip abroad shows local times.
public struct SpotClock {
    public let timeZone: TimeZone

    public init(_ timeZone: TimeZone) {
        self.timeZone = timeZone
    }

    /// "3 PM" or "15:00", following the person's settings.
    public func time(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.hour().minute()
        style.timeZone = timeZone
        return date.formatted(style)
    }

    /// "3 PM" without minutes, for chart axes and timelines.
    public func hour(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.hour()
        style.timeZone = timeZone
        return date.formatted(style)
    }

    /// "Thu".
    public func weekday(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated)
        style.timeZone = timeZone
        return date.formatted(style)
    }

    /// "Thu 3 PM".
    public func dayAndHour(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).hour()
        style.timeZone = timeZone
        return date.formatted(style)
    }

    /// "3 PM – 6 PM" or "Thu 9 PM – Fri 2 AM".
    public func window(_ interval: DateInterval) -> String {
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        if calendar.isDate(interval.start, inSameDayAs: interval.end.addingTimeInterval(-1)) {
            return "\(hour(interval.start)) – \(hour(interval.end))"
        }
        return "\(dayAndHour(interval.start)) – \(dayAndHour(interval.end))"
    }

    public func isToday(_ date: Date, now: Date = .now) -> Bool {
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        return calendar.isDate(date, inSameDayAs: now)
    }

    public var differsFromDevice: Bool {
        timeZone.secondsFromGMT() != TimeZone.current.secondsFromGMT()
    }
}

/// An arrow pointing the way the wind or water is going.
public struct FlowArrow: View {
    let degrees: Double

    /// - Parameter degrees: the direction the flow is going toward.
    public init(toward degrees: Double) {
        self.degrees = degrees
    }

    /// For wind and waves, which are reported as the direction they come from.
    public init(from degrees: Double) {
        self.degrees = degrees + 180
    }

    public var body: some View {
        Image(systemName: "location.north.fill")
            .rotationEffect(.degrees(degrees))
            .accessibilityHidden(true)
    }
}

/// A colored match label, such as "Good Match".
public struct MatchBadge: View {
    let match: Match

    public init(_ match: Match) {
        self.match = match
    }

    public var body: some View {
        Label(match.name, systemImage: SeaCatzPalette.symbol(for: match))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(SeaCatzPalette.color(for: match))
    }
}

/// Horizontal chips for choosing a sport.
public struct SportPicker: View {
    @Binding var sport: Sport

    public init(sport: Binding<Sport>) {
        _sport = sport
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Sport.allCases) { option in
                        Button {
                            withAnimation(.snappy) { sport = option }
                        } label: {
                            Label(option.name, systemImage: option.symbol)
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .foregroundStyle(option == sport ? Color.white : Color.primary)
                                .background(option == sport ? SeaCatzPalette.button : Color(.secondarySystemGroupedBackground),
                                            in: .capsule)
                        }
                        .buttonStyle(.plain)
                        .id(option)
                        .accessibilityAddTraits(option == sport ? .isSelected : [])
                    }
                }
                .padding(.horizontal)
            }
            .onAppear { proxy.scrollTo(sport, anchor: .center) }
        }
    }
}

/// "Weather and marine data by Open-Meteo.com", required by the data license (CC BY 4.0).
public struct DataAttribution: View {
    public init() {}

    public var body: some View {
        Text("Weather and marine data by [Open-Meteo.com](https://open-meteo.com), CC BY 4.0. Forecasts can be wrong; always check conditions yourself.")
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}

/// Switches the selected spot from any screen's toolbar.
public struct SpotMenu: View {
    @Environment(SpotStore.self) private var store

    public init() {}

    public var body: some View {
        Menu {
            Picker("Spot", selection: Binding(get: { store.selectedID }, set: { store.selectedID = $0 })) {
                ForEach(store.spots) { spot in
                    Text(spot.name).tag(spot.id)
                }
            }
        } label: {
            Label("Change Spot", systemImage: "mappin.and.ellipse")
        }
    }
}

/// An empty state for when there's no report yet, with a retry button.
public struct ReportUnavailable: View {
    @Environment(SpotStore.self) private var store

    public init() {}

    public var body: some View {
        if store.loading.contains(store.selectedID) {
            ProgressView("Getting conditions for \(store.selectedSpot.name)…")
        } else {
            ContentUnavailableView {
                Label("No Conditions Yet", systemImage: "water.waves.slash")
            } description: {
                Text(store.errors[store.selectedID] ?? "SeaCatz couldn't get conditions for \(store.selectedSpot.name).")
            } actions: {
                Button("Try Again") {
                    Task { await store.refresh(force: true) }
                }
                .buttonStyle(.borderedProminent)
                .tint(SeaCatzPalette.button)
            }
        }
    }
}

// MARK: - Official alerts

extension SeaCatzPalette {
    public static func color(for severity: AlertSeverity) -> Color {
        severity.isSerious ? poor : mixed
    }
}

/// The title, message and symbol for an alert status, so every screen says the same thing.
/// None of them says "all clear": no alert only means none was reported.
public struct AlertStatusText {
    public var title: LocalizedStringKey
    public var message: LocalizedStringKey
    public var symbol: String
    public var color: Color

    public init(_ status: AlertStatus) {
        switch status {
        case .notChecked:
            title = "Checking Official Alerts"
            message = "SeaCatz is checking Apple Weather for government alerts at this spot. Check local warnings before you go."
            symbol = "exclamationmark.shield"
            color = .secondary
        case .unsupported:
            title = "No Official Alerts for This Area"
            message = "Apple Weather doesn't have government alerts for this area. Check your local coast guard or weather service before you go."
            symbol = "exclamationmark.shield.fill"
            color = SeaCatzPalette.mixed
        case .unavailable:
            title = "Official Alerts Unavailable"
            message = "SeaCatz couldn't check for government alerts just now. Check local warnings before you go."
            symbol = "exclamationmark.shield.fill"
            color = SeaCatzPalette.mixed
        case .noneIssued:
            title = "No Official Alerts Reported"
            message = "Apple Weather reports no government alerts here. Alerts don't cover every hazard, such as rips or beach closures, so a good match still isn't a safety check."
            symbol = "shield.lefthalf.filled"
            color = SeaCatzPalette.sea
        case .active(let alerts, _):
            title = "^[\(alerts.count) Official Alert](inflect: true) in Effect"
            message = "Read the full alert before you decide anything."
            symbol = "exclamationmark.triangle.fill"
            color = SeaCatzPalette.color(for: alerts.map(\.severity).max() ?? .unknown)
        }
    }
}

/// The Apple Weather mark and a link to its data sources, required wherever alerts appear.
public struct AlertsAttributionView: View {
    @Environment(SpotStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        let attribution = store.alertsAttribution
        let markURL = colorScheme == .dark ? attribution.darkMarkURL : attribution.lightMarkURL
        HStack(spacing: 8) {
            Group {
                if let markURL {
                    AsyncImage(url: markURL) { image in
                        image.resizable().scaledToFit()
                    } placeholder: {
                        Text(attribution.serviceName)
                    }
                    .frame(height: 12)
                } else {
                    Text(attribution.serviceName)
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .accessibilityLabel(Text("Official alerts from \(attribution.serviceName)"))
            Link("Other data sources", destination: attribution.legalPageURL)
                .font(.caption)
        }
    }
}
