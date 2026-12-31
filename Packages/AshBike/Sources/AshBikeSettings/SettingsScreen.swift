import SwiftUI
import AshBikeData
import AshBikeModel
import CoreUI
import CoreUtil

/// App preferences.
public struct SettingsScreen: View {
    @Environment(RideRepository.self) private var repository
    @AppStorage(AppSettingsKeys.units) private var units: UnitSystem = .metric
    @AppStorage(AppSettingsKeys.riderWeightKg) private var weightKg: Double = 0

    public init() {}

    public var body: some View {
        Form {
            if repository.isTemporary {
                Section {
                    Label("Rides aren't being saved right now. Close AshBike and open it again.", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }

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
            Section {
                Label("Rides stay on this device and in Apple Health.", systemImage: "lock.shield")
                Label("No accounts, no servers.", systemImage: "icloud.slash")
                Label("No ads and no analytics.", systemImage: "eye.slash")
                Link(destination: Self.privacyPolicyURL) {
                    Label("Privacy Policy", systemImage: "hand.raised.fill")
                }
            } header: {
                Text("Privacy")
            } footer: {
                Text("Deleting the app deletes your rides in AshBike. Workouts saved to Apple Health stay there until you delete them in the Health app.")
            }
        }
        .navigationTitle("Settings")
    }

    /// The published policy; the same URL is in the App Store listing.
    private static let privacyPolicyURL = URL(string: "https://github.com/developerY/ProBase-iOS/blob/main/docs/ashbike/PrivacyPolicy.md")!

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
        .environment(RideRepository.preview())
}
