import SwiftUI
import SeaCatzModel
import SeaCatzData
import SeaCatzUI

/// The reasons behind a match: what helps, what holds it back, and how each system counted.
struct MatchDetailScreen: View {
    let assessment: Assessment
    let report: ConditionsReport
    private let units = Units()

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    MatchBadge(assessment.match)
                    Text(assessment.headline)
                        .font(.title2.bold())
                    Text(assessment.summary)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            if !assessment.reasonsFor.isEmpty {
                Section("Helping") {
                    ForEach(assessment.reasonsFor, id: \.self) { reason in
                        Label(reason, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.primary)
                            .labelStyle(ReasonLabelStyle(color: SeaCatzPalette.good))
                    }
                }
            }
            if !assessment.reasonsAgainst.isEmpty {
                Section("Holding It Back") {
                    ForEach(assessment.reasonsAgainst, id: \.self) { reason in
                        Label(reason, systemImage: "exclamationmark.triangle.fill")
                            .labelStyle(ReasonLabelStyle(color: SeaCatzPalette.mixed))
                    }
                }
            }

            Section {
                ForEach(assessment.factors) { factor in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Image(systemName: factor.kind.symbol)
                            .foregroundStyle(SeaCatzPalette.sea)
                            .frame(width: 24)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(factor.kind.name)
                                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                            Text(factor.detail)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Label(factor.status, systemImage: SeaCatzPalette.symbol(for: factor.rating))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(SeaCatzPalette.color(for: factor.rating))
                            .multilineTextAlignment(.trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("By System")
            } footer: {
                Text("Tide, weather and water describe conditions. Only thunderstorms among them change the match. An official alert in effect also lowers it.")
            }

            if let rules = Assessor().ruleBook.rules(for: assessment.sport) {
                Section {
                    LabeledContent("Preferred wind", value: units.preferences.speedRange(rules.preferredWind))
                    LabeledContent("Workable wind", value: units.preferences.speedRange(rules.acceptableWind))
                    if rules.minPreferredWave > 0 {
                        LabeledContent("Preferred waves", value: "\(units.preferences.height(rules.minPreferredWave))–\(units.preferences.height(rules.maxPreferredWave))")
                    } else {
                        LabeledContent("Preferred waves", value: "Up to \(units.preferences.height(rules.maxPreferredWave))")
                    }
                    LabeledContent("Waves too big above", value: units.preferences.height(rules.maxAcceptableWave))
                    if rules.minPreferredPeriod > 0 {
                        LabeledContent("Preferred wave period", value: "\(Int(rules.minPreferredPeriod)) s or longer")
                    }
                    LabeledContent("Gusts steady within", value: units.preferences.speed(rules.maxGustSpread))
                    LabeledContent("Current under", value: units.preferences.speed(rules.maxPreferredCurrent))
                } header: {
                    Text("\(assessment.sport.name) Rules")
                } footer: {
                    Text("Rules \(assessment.rulesLabel ?? ""), for intermediate riders. Your own limits may be different. The same readings always give the same match.")
                }
            }

            Section {
                Label {
                    Text("This is guidance, not a safety clearance. Official alerts don't cover every hazard. Check local warnings, look at the water, and never go out alone in conditions beyond your skill.")
                } icon: {
                    Image(systemName: "exclamationmark.shield.fill")
                        .foregroundStyle(SeaCatzPalette.mixed)
                }
                .font(.footnote)
            }
        }
        .navigationTitle(assessment.sport.name)
        .navigationBarTitleDisplayMode(.inline)
        .readableListWidth()
    }
}

private struct ReasonLabelStyle: LabelStyle {
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            configuration.icon
                .foregroundStyle(color)
            configuration.title
        }
    }
}
