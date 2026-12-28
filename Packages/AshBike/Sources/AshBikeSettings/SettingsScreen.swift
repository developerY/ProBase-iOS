import SwiftUI
import AshBikeModel
import CoreUI
import CoreUtil

/// App preferences.
public struct SettingsScreen: View {
    @AppStorage(AppSettingsKeys.units) private var units: UnitSystem = .metric

    public init() {}

    public var body: some View {
        Form {
            Section("Preferences") {
                Picker("Units", selection: $units) {
                    Text("Metric").tag(UnitSystem.metric)
                    Text("Imperial").tag(UnitSystem.imperial)
                }
            }
            Section("Coming Later") {
                NavigationLink("Bluetooth Sensors") { ComingSoonView("Bluetooth Sensors") }
                NavigationLink("Health") { ComingSoonView("Health") }
                NavigationLink("Bike Configuration") { ComingSoonView("Bike Configuration") }
            }
        }
        .navigationTitle("Settings")
    }
}

#Preview {
    NavigationStack { SettingsScreen() }
}
