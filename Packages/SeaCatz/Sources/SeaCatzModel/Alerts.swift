import Foundation

/// How serious an official alert is, as the issuing agency rates it.
public enum AlertSeverity: String, Codable, Sendable, Comparable, CaseIterable {
    case minor, moderate, severe, extreme, unknown

    public var name: String {
        switch self {
        case .minor: "Minor"
        case .moderate: "Moderate"
        case .severe: "Severe"
        case .extreme: "Extreme"
        case .unknown: "Severity Not Given"
        }
    }

    /// Severe and extreme alerts rule a session out.
    public var isSerious: Bool { self == .severe || self == .extreme }

    /// Orders alerts from least to most serious. An unrated alert counts as moderate.
    private var rank: Int {
        switch self {
        case .minor: 0
        case .moderate, .unknown: 1
        case .severe: 2
        case .extreme: 3
        }
    }

    public static func < (lhs: AlertSeverity, rhs: AlertSeverity) -> Bool { lhs.rank < rhs.rank }
}

/// A government weather alert in effect at a spot, such as a gale or small craft warning.
public struct OfficialAlert: Hashable, Sendable, Identifiable {
    /// What the alert is, in the agency's words, such as "Small Craft Advisory".
    public var summary: String
    /// The agency that issued it.
    public var source: String
    /// The area it covers, when the agency names one.
    public var region: String?
    public var severity: AlertSeverity
    /// The agency's full alert. Shown with every alert, as the data terms require.
    public var detailsURL: URL

    public var id: String { "\(detailsURL.absoluteString)|\(summary)" }

    public init(summary: String, source: String, region: String? = nil, severity: AlertSeverity, detailsURL: URL) {
        self.summary = summary
        self.source = source
        self.region = region
        self.severity = severity
        self.detailsURL = detailsURL
    }
}

/// What SeaCatz knows about official alerts at a spot.
///
/// There's deliberately no "all clear": `noneIssued` only means no alert was reported, and the
/// screens say so.
public enum AlertStatus: Hashable, Sendable {
    /// Not checked yet.
    case notChecked
    /// The alert service doesn't cover this area.
    case unsupported
    /// The check failed, or the service is temporarily unavailable.
    case unavailable
    /// No alerts were reported when checked.
    case noneIssued(checkedAt: Date)
    /// Alerts in effect, most serious first.
    case active([OfficialAlert], checkedAt: Date)

    /// Alerts in effect, if any.
    public var alerts: [OfficialAlert] {
        if case .active(let alerts, _) = self { alerts } else { [] }
    }

    public var checkedAt: Date? {
        switch self {
        case .noneIssued(let date), .active(_, let date): date
        default: nil
        }
    }

    /// Whether the status should be checked again.
    public func isStale(at now: Date, after interval: TimeInterval = 20 * 60) -> Bool {
        guard let checkedAt else { return true }
        return now.timeIntervalSince(checkedAt) > interval
    }

    /// Sorts alerts most serious first and drops duplicates.
    public static func with(_ alerts: [OfficialAlert], checkedAt: Date) -> AlertStatus {
        var seen = Set<String>()
        let unique = alerts.filter { seen.insert($0.id).inserted }
        guard !unique.isEmpty else { return .noneIssued(checkedAt: checkedAt) }
        return .active(unique.sorted { $0.severity > $1.severity }, checkedAt: checkedAt)
    }
}
