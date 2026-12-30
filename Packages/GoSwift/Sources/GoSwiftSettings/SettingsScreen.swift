import SwiftUI
import GoSwiftModel
import GoSwiftData
import GoSwiftUI

/// Personal caffeine limits, the water goal, units and Apple Health.
public struct SettingsScreen: View {
    @Environment(FuelStore.self) private var store
    @AppStorage(GoSwiftSettingsKeys.halfLifeHours) private var halfLife = 5.0
    @AppStorage(GoSwiftSettingsKeys.dailyLimitMg) private var dailyLimit = 400.0
    @AppStorage(GoSwiftSettingsKeys.sleepThresholdMg) private var sleepThreshold = 50.0
    @AppStorage(GoSwiftSettingsKeys.waterGoalMl) private var waterGoalMl = 2000.0
    @AppStorage(GoSwiftSettingsKeys.volumeUnit) private var unitRaw = VolumeUnit.localeDefault.rawValue
    @AppStorage(GoSwiftSettingsKeys.healthSync) private var healthSync = false
    @State private var confirmingDeleteAll = false

    public init() {}

    private var unit: VolumeUnit { VolumeUnit(rawValue: unitRaw) ?? .milliliters }

    public var body: some View {
        Form {
            Section {
                Stepper(value: $dailyLimit, in: 50...1000, step: 25) {
                    LabeledContent("Daily Limit", value: milligrams(dailyLimit))
                }
                Stepper(value: $halfLife, in: 2...10, step: 0.5) {
                    LabeledContent("Half-Life") {
                        Text("\(halfLife.formatted(.number.precision(.fractionLength(0...1)))) hours")
                    }
                }
                Stepper(value: $sleepThreshold, in: 10...150, step: 10) {
                    LabeledContent("Sleep-Ready Below", value: milligrams(sleepThreshold))
                }
                Button("Restore Defaults") {
                    dailyLimit = 400
                    halfLife = 5
                    sleepThreshold = 50
                }
                .disabled(dailyLimit == 400 && halfLife == 5 && sleepThreshold == 50)
            } header: {
                Text("Caffeine")
            } footer: {
                Text("400 mg a day is a common upper guideline for healthy adults. Half-life is usually 3 to 7 hours, and longer during pregnancy or with some medicines. Ask your doctor what's right for you.")
            }

            Section("Water") {
                Picker("Units", selection: $unitRaw) {
                    ForEach(VolumeUnit.allCases) { unit in
                        Text(unit == .milliliters ? "Milliliters" : "Ounces").tag(unit.rawValue)
                    }
                }
                Picker("Daily Goal", selection: goalBinding) {
                    ForEach(unit.goalChoices, id: \.self) { value in
                        Text("\(Int(value)) \(unit.symbol)").tag(value)
                    }
                }
            }

            Section {
                if AppleHealthSync.isAvailable {
                    Toggle("Save to Apple Health", isOn: $healthSync)
                    if healthSync, let message = store.healthError {
                        Label(message, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                } else {
                    Text("Apple Health isn't available on this device.")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Apple Health")
            } footer: {
                Text("Off by default. When on, each drink you log is also saved to Apple Health as water or caffeine, and removed there if you delete it here. GoSwift never reads your health data.")
            }

            Section {
                Button("Delete All Drinks", role: .destructive) {
                    confirmingDeleteAll = true
                }
                .disabled(store.intakes.isEmpty)
            } footer: {
                Text("Your log is kept only on this iPhone. GoSwift has no account and sends nothing anywhere.")
            }

            Section("About") {
                Text("GoSwift is a general wellness app. Its caffeine estimates come from a simple half-life model and aren't medical advice.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
        .confirmationDialog("Delete every drink you've logged?", isPresented: $confirmingDeleteAll, titleVisibility: .visible) {
            Button("Delete All", role: .destructive) { store.deleteAll() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(healthSync ? "They're also removed from Apple Health. This can't be undone." : "This can't be undone.")
        }
    }

    /// The goal in the chosen unit, stored in milliliters. Snaps to the nearest choice.
    private var goalBinding: Binding<Double> {
        Binding {
            unit.fromMilliliters(unit.snappedGoalMl(waterGoalMl))
        } set: {
            waterGoalMl = unit.toMilliliters($0)
        }
    }
}

#Preview {
    NavigationStack { SettingsScreen() }
        .environment(FuelStore.preview())
}
