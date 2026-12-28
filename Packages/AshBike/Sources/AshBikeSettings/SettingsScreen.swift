import SwiftUI
import AshBikeModel
import CoreUI
import CoreUtil

/// App preferences.
public struct SettingsScreen: View {
    @AppStorage(AppSettingsKeys.units) private var units: UnitSystem = .metric
    @AppStorage(AppSettingsKeys.riderWeightKg) private var weightKg: Double = 0

    public init() {}

    public var body: some View {
        Form {
            Section("Preferences") {
                Picker("Units", selection: $units) {
                    Text("Metric").tag(UnitSystem.metric)
                    Text("Imperial").tag(UnitSystem.imperial)
                }
            }
            Section("Rider") {
                NavigationLink {
                    RiderProfileScreen()
                } label: {
                    LabeledContent("Rider Profile", value: weightSummary)
                }
            }
            Section("Coming Later") {
                NavigationLink("Bluetooth Sensors") { ComingSoonView("Bluetooth Sensors") }
                NavigationLink("Bike Configuration") { ComingSoonView("Bike Configuration") }
            }
        }
        .navigationTitle("Settings")
    }

    private var weightSummary: String {
        guard weightKg > 0 else { return String(localized: "Not Set") }
        let measurement = Measurement(value: weightKg, unit: UnitMass.kilograms)
            .converted(to: units == .metric ? .kilograms : .pounds)
        return measurement.formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                                  numberFormatStyle: .number.precision(.fractionLength(0))))
    }
}

#Preview {
    NavigationStack { SettingsScreen() }
}
