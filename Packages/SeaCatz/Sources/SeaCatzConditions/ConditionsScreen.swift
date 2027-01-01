import SwiftUI
import SeaCatzModel
import SeaCatzData
import SeaCatzUI

/// The dashboard: how well conditions suit the chosen sport, and every reading behind it.
public struct ConditionsScreen: View {
    @Environment(SpotStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @AppStorage(SeaCatzSettingsKeys.sport) private var sport = Sport.wingFoiling
    private let units = Units()
    private let showSafety: () -> Void
    @State private var detail: ConditionTile?

    public init(showSafety: @escaping () -> Void) {
        self.showSafety = showSafety
    }

    public var body: some View {
        Group {
            if let report = store.selectedReport {
                content(report)
            } else {
                ReportUnavailable()
            }
        }
        .navigationTitle(store.selectedSpot.name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { SpotMenu() }
        }
        .task(id: store.selectedID) { await store.refresh() }
        .sheet(item: $detail) { tile in
            ConditionDetailSheet(tile: tile, report: store.selectedReport)
        }
    }

    private func content(_ report: ConditionsReport) -> some View {
        let now = Date.now
        let assessment = Assessor().assess(report, sport: sport, now: now, units: units.preferences,
                                           alerts: store.selectedAlerts.alerts)
        let clock = SpotClock(report.timeZone)
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SportPicker(sport: $sport)
                    .padding(.horizontal, -16)
                StatusBanner(report: report, error: store.errors[store.selectedID], clock: clock, now: now)
                NavigationLink {
                    MatchDetailScreen(assessment: assessment, report: report)
                } label: {
                    MatchCard(assessment: assessment, clock: clock)
                }
                .buttonStyle(.plain)
                AlertNotice(status: store.selectedAlerts, action: showSafety)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: sizeClass == .regular ? 200 : 160), spacing: 12)], spacing: 12) {
                    ForEach(ConditionTile.tiles(for: report, now: now, units: units.preferences, clock: clock)) { tile in
                        Button { detail = tile } label: { ConditionTileView(tile: tile) }
                            .buttonStyle(.plain)
                    }
                }
                ReportFooter(report: report, clock: clock)
            }
            .padding()
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .refreshable { await store.refresh(force: true) }
    }
}

// MARK: - Match card

private struct MatchCard: View {
    let assessment: Assessment
    let clock: SpotClock

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                MatchBadge(assessment.match)
                Spacer()
                Text("Why?")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            Text(assessment.headline)
                .font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)
            Text(assessment.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if assessment.match.isRated {
                Divider()
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Best Window")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(assessment.bestWindow.map { bestWindowText($0) } ?? "None in the next 24 hours")
                            .font(.subheadline.weight(.semibold))
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Outlook")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(assessment.outlook.name)
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20)
                .fill(SeaCatzPalette.color(for: assessment.match))
                .frame(width: 6)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows the reasons behind this match")
    }

    private func bestWindowText(_ window: DateInterval) -> String {
        let text = clock.window(window)
        return clock.isToday(window.start) ? text : "\(clock.weekday(window.start)) \(text)"
    }
}

// MARK: - Banners

/// Says when the conditions shown are old, or the last update failed.
private struct StatusBanner: View {
    let report: ConditionsReport
    let error: String?
    let clock: SpotClock
    let now: Date

    var body: some View {
        if let error {
            Label {
                Text("Showing conditions from \(clock.time(report.fetchedAt)). \(error)")
            } icon: {
                Image(systemName: "wifi.exclamationmark")
            }
            .font(.footnote)
            .foregroundStyle(SeaCatzPalette.mixed)
        } else if report.isStale(at: now, after: 3 * 3600) {
            Label("These conditions are from \(clock.dayAndHour(report.fetchedAt)). Pull down to update.", systemImage: "clock.badge.exclamationmark")
                .font(.footnote)
                .foregroundStyle(SeaCatzPalette.mixed)
        }
    }
}

/// Official alerts for the spot, or plainly why there are none to show. Never an "all clear".
private struct AlertNotice: View {
    let status: AlertStatus
    let action: () -> Void

    var body: some View {
        let text = AlertStatusText(status)
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: text.symbol)
                    .font(.title3)
                    .foregroundStyle(text.color)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(text.title)
                        .font(.subheadline.weight(.semibold))
                    if status.alerts.isEmpty {
                        Text(text.message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        ForEach(status.alerts.prefix(3)) { alert in
                            Text("\(alert.summary), from \(alert.source)")
                                .font(.footnote)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if status.alerts.count > 3 {
                            Text("and ^[\(status.alerts.count - 3) more](inflect: true)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Text("Tap to read the full alerts.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding()
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
            .overlay {
                if !status.alerts.isEmpty {
                    RoundedRectangle(cornerRadius: 16).strokeBorder(text.color, lineWidth: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens Safety")
    }
}

private struct ReportFooter: View {
    let report: ConditionsReport
    let clock: SpotClock
    private let units = Units()

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Updated \(clock.time(report.fetchedAt))\(clock.differsFromDevice ? " \(report.timeZone.abbreviation() ?? "")" : ""). Forecast point \(distance) from \(report.spot.name).")
                .font(.caption)
                .foregroundStyle(.secondary)
            if clock.differsFromDevice {
                Text("Times are local to \(report.spot.name).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            DataAttribution()
            AlertsAttributionView()
        }
        .padding(.top, 4)
    }

    private var distance: String {
        let km = report.gridDistanceKilometers
        // Follow the person's unit choice rather than the region, so it matches the rest of the screen.
        let measurement = units.preferences.height == .feet
            ? Measurement(value: km, unit: UnitLength.kilometers).converted(to: .miles)
            : Measurement(value: km, unit: UnitLength.kilometers)
        return measurement.formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0))))
    }
}
