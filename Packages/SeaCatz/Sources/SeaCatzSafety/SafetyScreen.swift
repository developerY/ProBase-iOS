import SwiftUI
import SeaCatzModel
import SeaCatzData
import SeaCatzUI

/// What SeaCatz can't tell you, what to check yourself, and a checklist for your sport.
///
/// Official alerts come from Apple Weather where it has them. SeaCatz never shows "all clear":
/// when no alert is reported it says that alerts don't cover every hazard, and points to local
/// authorities.
public struct SafetyScreen: View {
    @Environment(SpotStore.self) private var store
    @AppStorage(SeaCatzSettingsKeys.sport) private var sport = Sport.wingFoiling
    @State private var checked: Set<String> = []

    public init() {}

    public var body: some View {
        List {
            alertsSection

            if let report = store.selectedReport {
                Section("Right Now at \(report.spot.name)") {
                    if report.current.hasStormRisk {
                        Label("Thunderstorms are forecast. Stay off the water and away from the beach when there's lightning.", systemImage: "cloud.bolt.rain.fill")
                            .foregroundStyle(SeaCatzPalette.poor)
                    }
                    if let gust = report.current.windGust, gust > 17 {
                        Label("Gale-force gusts are forecast.", systemImage: "wind")
                            .foregroundStyle(SeaCatzPalette.poor)
                    }
                    if let water = report.current.waterTemperature {
                        Label(waterAdvice(water), systemImage: "thermometer.medium")
                    }
                    if let direction = report.current.windDirection {
                        Label("Wind from the \(Compass.point(direction)). Know whether that's onshore, offshore or along the shore at your spot. Offshore wind can carry you out to sea.", systemImage: "wind")
                    }
                    if !report.hasMarineData {
                        Label("There's no wave, tide or current data for this spot.", systemImage: "water.waves.slash")
                            .foregroundStyle(.secondary)
                    }
                    Label("SeaCatz has no water quality data. Check local beach water reports, especially after heavy rain.", systemImage: "drop.triangle")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                ForEach(checklist, id: \.self) { item in
                    Button {
                        if checked.contains(item) { checked.remove(item) } else { checked.insert(item) }
                    } label: {
                        Label {
                            Text(item).foregroundStyle(.primary)
                        } icon: {
                            Image(systemName: checked.contains(item) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(checked.contains(item) ? SeaCatzPalette.good : .secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(checked.contains(item) ? .isSelected : [])
                }
            } header: {
                HStack {
                    Text("Before \(sport.name)")
                    Spacer()
                    if !checked.isEmpty {
                        Button("Clear") { checked = [] }
                            .font(.subheadline)
                            .textCase(nil)
                    }
                }
            } footer: {
                Text("\(checked.intersection(checklist).count) of \(checklist.count) checked. The checklist resets when you close SeaCatz.")
            }

            Section("In an Emergency") {
                Label("Call your local emergency number. At sea, use VHF channel 16 if you have a radio.", systemImage: "phone.fill")
                Label("Stay with your board or boat. It floats and makes you easier to see.", systemImage: "lifepreserver")
                Label("If a current carries you out, don't swim against it. Swim parallel to the shore, or float and signal for help.", systemImage: "arrow.left.and.right")
            }

            Section {
                Text("SeaCatz matches forecasts to sport rules to help you plan. It isn't a safety service, and forecasts can be wrong. You're responsible for deciding whether it's safe to go out.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Safety")
        .task(id: store.selectedID) { await store.refresh() }
        .refreshable { await store.refresh(force: true) }
        .readableListWidth()
        .onChange(of: sport) { checked = [] }
    }

    @ViewBuilder
    private var alertsSection: some View {
        let status = store.selectedAlerts
        let text = AlertStatusText(status)
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Label(text.title, systemImage: text.symbol)
                    .font(.headline)
                    .foregroundStyle(text.color)
                Text(text.message)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 4)
            ForEach(status.alerts) { alert in
                VStack(alignment: .leading, spacing: 6) {
                    Text(alert.summary)
                        .font(.body.weight(.semibold))
                    Text(alert.severity.name)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(SeaCatzPalette.color(for: alert.severity))
                    if let region = alert.region, !region.isEmpty {
                        Text(region)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Link(destination: alert.detailsURL) {
                        Label("Read the alert from \(alert.source)", systemImage: "arrow.up.right.square")
                            .font(.subheadline)
                    }
                }
                .padding(.vertical, 2)
            }
        } header: {
            Text("Official Alerts at \(store.selectedSpot.name)")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Government weather alerts, where Apple Weather has them. They don't cover every hazard: check your local coast guard, weather service or lifeguards before you go out.")
                AlertsAttributionView()
            }
        }
    }

    private func waterAdvice(_ celsius: Double) -> String {
        let units = Units().preferences
        let temperature = units.temperature(celsius)
        switch celsius {
        case ..<10: return "Water is \(temperature). Cold water shock can happen within a minute. Wear a thick wetsuit, boots and a hood."
        case ..<15: return "Water is \(temperature). Wear a full wetsuit."
        case ..<20: return "Water is \(temperature). Most people want a wetsuit."
        default: return "Water is \(temperature)."
        }
    }

    private var checklist: [String] {
        var items = [
            "Checked official marine and weather warnings",
            "Told someone where I'm going and when I'll be back",
            "Know the local hazards: rocks, currents, shipping and swimming areas",
        ]
        switch sport {
        case .wingFoiling:
            items += ["Leash on, and helmet and impact vest on", "Wing and foil checked for damage", "Wind isn't offshore"]
        case .kitesurfing, .parawing:
            items += ["Safety release and leash checked", "Lines checked for wear and tangles", "Clear launch area, with a helper", "Wind isn't offshore"]
        case .windsurfing:
            items += ["Uphaul, lines and harness checked", "Wind isn't offshore"]
        case .surfing:
            items += ["Leash checked", "Know where the rips and channels are", "Watched a few sets before paddling out"]
        case .paddleboarding:
            items += ["Leash and life jacket on", "Plan to paddle upwind first, so the way back is easier", "Phone in a waterproof case"]
        case .sailing:
            items += ["Life jackets for everyone on board", "VHF radio or phone in a waterproof case", "Reefing and capsize plan"]
        }
        return items
    }
}
