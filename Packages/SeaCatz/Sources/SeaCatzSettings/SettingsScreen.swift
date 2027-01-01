import SwiftUI
import SeaCatzModel
import SeaCatzData
import SeaCatzUI

/// Units, sport, where the data comes from, and clearing data.
public struct SettingsScreen: View {
    @Environment(SpotStore.self) private var store
    @AppStorage(SeaCatzSettingsKeys.sport) private var sport = Sport.wingFoiling
    @AppStorage(SeaCatzSettingsKeys.speedUnit) private var speed = SpeedUnit.knots
    @AppStorage(SeaCatzSettingsKeys.heightUnit) private var height = HeightUnit.meters
    @AppStorage(SeaCatzSettingsKeys.temperatureUnit) private var temperature = TemperatureUnit.celsius
    @State private var confirmsReset = false
    @State private var clearedCache = false

    public init() {}

    public var body: some View {
        Form {
            Section("Sport") {
                Picker("Sport", selection: $sport) {
                    ForEach(Sport.allCases) { Label($0.name, systemImage: $0.symbol).tag($0) }
                }
            }

            Section("Units") {
                Picker("Wind and Current", selection: $speed) {
                    ForEach(SpeedUnit.allCases) { Text($0.name).tag($0) }
                }
                Picker("Waves and Tide", selection: $height) {
                    ForEach(HeightUnit.allCases) { Text($0.name).tag($0) }
                }
                Picker("Temperature", selection: $temperature) {
                    ForEach(TemperatureUnit.allCases) { Text($0.name).tag($0) }
                }
            }

            Section {
                Link(destination: URL(string: "https://open-meteo.com")!) {
                    LabeledContent("Forecasts", value: "Open-Meteo.com")
                }
                Link(destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!) {
                    LabeledContent("Data License", value: "CC BY 4.0")
                }
                Link(destination: store.alertsAttribution.legalPageURL) {
                    LabeledContent("Official Alerts", value: store.alertsAttribution.serviceName)
                }
            } header: {
                Text("Data")
            } footer: {
                Text("To get conditions, SeaCatz sends a spot's coordinates, and nothing else, to Open-Meteo, and to Apple WeatherKit for official alerts. Place search and names come from Apple Maps.")
            }

            Section {
                Button("Clear Saved Conditions") {
                    store.clearCache()
                    clearedCache = true
                }
                .disabled(clearedCache)
                Button("Reset Spots", role: .destructive) { confirmsReset = true }
                    .confirmationDialog("Reset your spots?", isPresented: $confirmsReset, titleVisibility: .visible) {
                        Button("Reset Spots", role: .destructive) { store.resetSpots() }
                    } message: {
                        Text("Your own spots are removed and the starting spots come back.")
                    }
            } footer: {
                Text(clearedCache ? "Saved conditions cleared. New ones download when you open a spot." : "Saved conditions let SeaCatz show the last forecast when you're offline.")
            }

            Section {
                Link("Privacy Policy", destination: URL(string: "https://github.com/developerY/ProBase-iOS/blob/main/docs/seacatz/PrivacyPolicy.md")!)
                Link("Support", destination: URL(string: "https://github.com/developerY/ProBase-iOS/blob/main/docs/seacatz/Support.md")!)
            } header: {
                Text("Privacy")
            } footer: {
                Text("SeaCatz has no account, no ads and no analytics. Your spots stay on this device. Your location is used only when you tap the location button, to add a spot.")
            }

            Section {
                LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                Text("SeaCatz matches forecasts to sport rules to help you plan. It isn't a safety service. Official alerts don't cover every hazard, and forecasts can be wrong. Always check local warnings and conditions yourself.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } header: {
                Text("About")
            }
        }
        .navigationTitle("Settings")
        .readableListWidth()
    }
}
