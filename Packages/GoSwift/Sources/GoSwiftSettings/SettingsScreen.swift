import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers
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

    private static let privacyPolicy = URL(string: "https://github.com/developerY/ProBase-iOS/blob/main/docs/goswift/PrivacyPolicy.md")

    public var body: some View {
        Form {
            if store.isTemporary {
                Section {
                    Label {
                        Text("GoSwift couldn't open your saved log, so drinks you log now won't be kept after you close the app. Your saved log hasn't been deleted. Restart GoSwift to try again.")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }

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
                NavigationLink("Find a Limit for You") {
                    ReferenceLimitScreen(unit: unit) { dailyLimit = $0 }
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
                ShareLink(item: LogFile(intakes: store.intakes),
                          preview: SharePreview(Text("GoSwift Log"), image: Image(systemName: "tablecells"))) {
                    Label("Export Log as CSV", systemImage: "square.and.arrow.up")
                }
                .disabled(store.intakes.isEmpty)
                Button("Delete All Drinks", role: .destructive) {
                    confirmingDeleteAll = true
                }
                .disabled(store.intakes.isEmpty)
                .confirmationDialog("Delete every drink you've logged?", isPresented: $confirmingDeleteAll, titleVisibility: .visible) {
                    Button("Delete All", role: .destructive) { store.deleteAll() }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text(healthSync ? "They're also removed from Apple Health. This can't be undone." : "This can't be undone.")
                }
            } header: {
                Text("Your Log")
            } footer: {
                Text("Your log is kept only on this device. The export is a spreadsheet file you can save or share.")
            }

            Section {
                Label("Your log stays on this device.", systemImage: "lock.shield")
                Label("No accounts, no ads and no analytics.", systemImage: "eye.slash")
                if let privacyPolicy = Self.privacyPolicy {
                    Link(destination: privacyPolicy) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
            } header: {
                Text("Privacy")
            }

            Section("About") {
                Text("GoSwift is a general wellness app. Its caffeine estimates come from a simple half-life model and aren't medical advice.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .readableListWidth()
        .navigationTitle("Settings")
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

/// The log as a CSV file, made when it's shared.
struct LogFile: Transferable {
    let intakes: [Intake]

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let url = FileManager.default.temporaryDirectory.appending(path: String(localized: "GoSwift Log") + ".csv")
            try Data(LogExport.csv(file.intakes).utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

/// Suggests a daily caffeine limit from weight. Informational only.
struct ReferenceLimitScreen: View {
    /// Pounds go with ounces, kilograms with milliliters.
    let unit: VolumeUnit
    let use: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var weight: Double?
    @State private var ageGroup: ReferenceLimit.AgeGroup = .adult
    @FocusState private var weightFocused: Bool

    private var usesPounds: Bool { unit == .ounces }

    var body: some View {
        let weightKg = weight.map { usesPounds ? $0 * ReferenceLimit.kgPerPound : $0 }
        let limit = weightKg.flatMap { ReferenceLimit.milligrams(weightKg: $0, ageGroup: ageGroup) }
        Form {
            Section {
                HStack {
                    TextField("Weight", value: $weight, format: .number)
                        .keyboardType(.decimalPad)
                        .focused($weightFocused)
                    Text(usesPounds ? "lb" : "kg").foregroundStyle(.secondary)
                }
                Picker("Age", selection: $ageGroup) {
                    ForEach(ReferenceLimit.AgeGroup.allCases) { Text($0.title).tag($0) }
                }
            } footer: {
                Text("GoSwift doesn't save your weight. It's only used for this estimate.")
            }

            if let limit {
                Section {
                    LabeledContent("Reference Limit") {
                        Text(milligrams(limit)).font(.title3.bold()).foregroundStyle(GoSwiftPalette.caffeine)
                    }
                    Button("Use This Limit") {
                        use(limit)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            } else if weight != nil {
                Section {
                    Text("Enter a weight between \(Int(usesPounds ? 66 : 30)) and \(Int(usesPounds ? 550 : 250)) \(usesPounds ? "lb" : "kg").")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Text("For healthy adults this is about 5.7 mg per kg of body weight, never more than 400 mg a day. For teens 16 and 17 it's 2.5 mg per kg, never more than 100 mg. These are general guidelines, not medical advice. If you're pregnant, take medicine or have a health condition, ask your doctor.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Find a Limit")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { weightFocused = false }
            }
        }
    }
}

#Preview {
    NavigationStack { SettingsScreen() }
        .environment(FuelStore.preview())
}
