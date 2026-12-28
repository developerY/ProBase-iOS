import SwiftUI
import AshBikeData
import AshBikeModel
import CoreUtil

/// Weight and height, used to estimate calories when Apple Health has no energy data for a ride.
/// Values are stored in kg and cm, and shown in the rider's chosen units.
struct RiderProfileScreen: View {
    @AppStorage(AppSettingsKeys.units) private var units: UnitSystem = .metric
    @AppStorage(AppSettingsKeys.riderWeightKg) private var weightKg: Double = 0
    @AppStorage(AppSettingsKeys.riderHeightCm) private var heightCm: Double = 0

    @State private var importing = false
    @State private var importMessage: LocalizedStringKey?

    var body: some View {
        Form {
            Section {
                LabeledContent("Weight") {
                    NumberField(value: weightBinding, unit: units == .metric ? "kg" : "lb")
                }
                if units == .metric {
                    LabeledContent("Height") {
                        NumberField(value: heightBinding(.centimeters), unit: "cm")
                    }
                } else {
                    LabeledContent("Height") {
                        HStack(spacing: 12) {
                            NumberField(value: feetBinding, unit: "ft")
                                .accessibilityLabel("Height, feet")
                            NumberField(value: inchesBinding, unit: "in")
                                .accessibilityLabel("Height, inches")
                        }
                    }
                }
            } footer: {
                Text("AshBike uses your weight to estimate calories when Apple Health doesn't record any, for example when you ride without an Apple Watch.")
            }

            Section {
                Button {
                    Task { await importFromHealth() }
                } label: {
                    HStack {
                        Label("Import from Apple Health", systemImage: "heart.text.square")
                        Spacer()
                        if importing { ProgressView() }
                    }
                }
                .disabled(importing)
            } footer: {
                if let importMessage {
                    Text(importMessage)
                }
            }
        }
        .navigationTitle("Rider Profile")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Unit conversion

    /// Weight in the display unit; `nil` (an empty field) when not set.
    private var weightBinding: Binding<Double?> {
        Binding {
            guard weightKg > 0 else { return nil }
            return units == .metric ? weightKg : Measurement(value: weightKg, unit: UnitMass.kilograms).converted(to: UnitMass.pounds).value
        } set: { newValue in
            guard let newValue, newValue > 0 else { weightKg = 0; return }
            weightKg = units == .metric ? newValue : Measurement(value: newValue, unit: UnitMass.pounds).converted(to: UnitMass.kilograms).value
        }
    }

    private func heightBinding(_ unit: UnitLength) -> Binding<Double?> {
        Binding {
            heightCm > 0 ? Measurement(value: heightCm, unit: UnitLength.centimeters).converted(to: unit).value : nil
        } set: { newValue in
            guard let newValue, newValue > 0 else { heightCm = 0; return }
            heightCm = Measurement(value: newValue, unit: unit).converted(to: UnitLength.centimeters).value
        }
    }

    private var totalInches: Double {
        Measurement(value: heightCm, unit: UnitLength.centimeters).converted(to: UnitLength.inches).value
    }

    private var feetBinding: Binding<Double?> {
        Binding {
            heightCm > 0 ? (totalInches / 12).rounded(.down) : nil
        } set: { newFeet in
            let inches = heightCm > 0 ? totalInches.truncatingRemainder(dividingBy: 12) : 0
            setHeight(inches: (newFeet ?? 0) * 12 + inches)
        }
    }

    private var inchesBinding: Binding<Double?> {
        Binding {
            heightCm > 0 ? totalInches.truncatingRemainder(dividingBy: 12).rounded() : nil
        } set: { newInches in
            let feet = heightCm > 0 ? (totalInches / 12).rounded(.down) : 0
            setHeight(inches: feet * 12 + (newInches ?? 0))
        }
    }

    private func setHeight(inches: Double) {
        heightCm = inches > 0 ? Measurement(value: inches, unit: UnitLength.inches).converted(to: UnitLength.centimeters).value : 0
    }

    // MARK: - Apple Health

    private func importFromHealth() async {
        importing = true
        defer { importing = false }
        do {
            let latest = try await HealthProfileReader().latest()
            if let weight = latest.weightKg { weightKg = weight }
            if let height = latest.heightCm { heightCm = height }
            switch (latest.weightKg, latest.heightCm) {
            case (nil, nil):
                importMessage = "Apple Health has no weight or height for you, or AshBike doesn't have access. You can allow access in the Health app under Sharing → Apps → AshBike."
            case (_?, nil):
                importMessage = "Imported weight. Apple Health has no height."
            case (nil, _?):
                importMessage = "Imported height. Apple Health has no weight."
            case (_?, _?):
                importMessage = "Imported weight and height from Apple Health."
            }
        } catch {
            importMessage = "Apple Health isn't available on this device."
        }
    }
}

/// A right-aligned decimal field with a unit label, e.g. "72.5 kg".
private struct NumberField: View {
    @Binding var value: Double?
    let unit: String

    var body: some View {
        HStack(spacing: 4) {
            TextField("—", value: $value, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(minWidth: 44, maxWidth: 80)
            Text(unit)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    NavigationStack { RiderProfileScreen() }
}
