import SwiftUI
import UIKit
import GoSwiftModel
import GoSwiftData

public enum GoSwiftPalette {
    /// Deep emerald for filled buttons with white text, in light and dark mode.
    public static let button = Color(red: 0.02, green: 0.47, blue: 0.34) // #047857
    /// Caffeine: roasted amber, readable as text on white and on black.
    public static let caffeine = Color(uiColor: dynamicColor(
        light: UIColor(red: 0.66, green: 0.33, blue: 0.05, alpha: 1),   // #A8540D
        dark: UIColor(red: 0.98, green: 0.75, blue: 0.36, alpha: 1)))   // #FBBF5C
    /// Water: clear blue, readable as text on white and on black.
    public static let water = Color(uiColor: dynamicColor(
        light: UIColor(red: 0.05, green: 0.40, blue: 0.75, alpha: 1),   // #0D66BF
        dark: UIColor(red: 0.45, green: 0.75, blue: 1.0, alpha: 1)))    // #73BFFF
}

/// A color that switches between light and dark values.
///
/// The UI modules default to the main actor, but UIKit can ask for the color from SwiftUI's
/// render thread. Building the provider in a `nonisolated` function keeps it free of main-actor
/// checks, which would otherwise crash the app.
private nonisolated func dynamicColor(light: UIColor, dark: UIColor) -> UIColor {
    UIColor { traits in traits.userInterfaceStyle == .dark ? dark : light }
}

extension View {
    /// Keeps list rows a comfortable width on iPad instead of stretching edge to edge.
    public func readableListWidth() -> some View {
        modifier(ReadableListWidth())
    }
}

private struct ReadableListWidth: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        if sizeClass == .regular {
            content.contentMargins(.horizontal, 140, for: .scrollContent)
        } else {
            // Keep the system's usual list insets on iPhone.
            content
        }
    }
}

/// Caffeine settings from the person's preferences.
public struct CaffeinePreferences: DynamicProperty {
    @AppStorage(GoSwiftSettingsKeys.halfLifeHours) private var halfLife = 5.0
    @AppStorage(GoSwiftSettingsKeys.dailyLimitMg) private var limit = 400.0
    @AppStorage(GoSwiftSettingsKeys.sleepThresholdMg) private var threshold = 50.0

    public init() {}

    public var settings: CaffeineSettings {
        CaffeineSettings(halfLifeHours: halfLife, dailyLimitMg: limit, sleepThresholdMg: threshold)
    }
}

/// "126 mg".
public func milligrams(_ mg: Double) -> String {
    "\(Int(mg.rounded()).formatted()) mg"
}

/// Floating Liquid Glass buttons for logging water and caffeine from anywhere.
public struct QuickLogBar: View {
    @Binding var sheet: LogSheet?

    public init(sheet: Binding<LogSheet?>) {
        _sheet = sheet
    }

    public var body: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    sheet = .water
                } label: {
                    Label("Water", systemImage: "drop.fill")
                        .font(.headline)
                        .padding(.horizontal, 6)
                }
                .tint(GoSwiftPalette.water)
                Button {
                    sheet = .caffeine
                } label: {
                    Label("Caffeine", systemImage: "cup.and.heat.waves.fill")
                        .font(.headline)
                        .padding(.horizontal, 6)
                }
                .tint(GoSwiftPalette.caffeine)
            }
            .buttonStyle(.glass)
            .controlSize(.large)
        }
        .padding(.bottom, 8)
    }
}

public enum LogSheet: String, Identifiable {
    case water, caffeine
    public var id: String { rawValue }
}

extension View {
    /// Presents the water or caffeine log sheet.
    public func logSheet(_ sheet: Binding<LogSheet?>) -> some View {
        self.sheet(item: sheet) { kind in
            switch kind {
            case .water: WaterLogSheet()
            case .caffeine: CaffeineLogSheet()
            }
        }
    }
}

// MARK: - Water

struct WaterLogSheet: View {
    @Environment(FuelStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage(GoSwiftSettingsKeys.volumeUnit) private var unitRaw = VolumeUnit.localeDefault.rawValue
    @State private var amount: Double?
    @State private var date = Date.now
    @FocusState private var amountFocused: Bool

    private var unit: VolumeUnit { VolumeUnit(rawValue: unitRaw) ?? .milliliters }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 10) {
                        ForEach(unit.quickAmounts, id: \.self) { value in
                            Button {
                                log(unit.toMilliliters(value))
                            } label: {
                                VStack(spacing: 4) {
                                    Image(systemName: value == unit.quickAmounts.first ? "drop.fill" : "waterbottle.fill")
                                        .font(.title2)
                                    Text("\(Int(value)) \(unit.symbol)")
                                        .font(.subheadline.weight(.semibold))
                                }
                                .frame(maxWidth: .infinity, minHeight: 72)
                                .foregroundStyle(.white)
                                .background(GoSwiftPalette.button, in: .rect(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("Log \(Int(value)) \(unit.symbol)"))
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                } header: {
                    Text("Tap to Log")
                }

                Section("Other Amount") {
                    HStack {
                        TextField("Amount", value: $amount, format: .number)
                            .keyboardType(.decimalPad)
                            .focused($amountFocused)
                        Text(unit.symbol).foregroundStyle(.secondary)
                    }
                    DatePicker("Time", selection: $date, in: ...Date.now)
                }
            }
            .navigationTitle("Log Water")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    // Not .confirm: that fills with the light dark-mode accent, unreadable under white text.
                    Button("Log") {
                        if let amount { log(unit.toMilliliters(amount)) }
                    }
                    .fontWeight(.semibold)
                    .disabled((amount ?? 0) <= 0)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { amountFocused = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func log(_ ml: Double) {
        store.log(Intake(kind: .water, amount: ml, date: date, source: String(localized: "Water")))
        dismiss()
    }
}

// MARK: - Caffeine

struct CaffeineLogSheet: View {
    @Environment(FuelStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    private let preferences = CaffeinePreferences()
    @State private var selected: Drink?
    /// Filled in when a drink is picked, and editable for the real label amount.
    @State private var mg: Double?
    @State private var date = Date.now
    @FocusState private var amountFocused: Bool

    private var amount: Double? { mg }

    var body: some View {
        let settings = preferences.settings
        NavigationStack {
            Form {
                Section {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                        ForEach(Drink.presets) { drink in
                            let isSelected = selected == drink
                            Button {
                                selected = drink
                                mg = drink.caffeineMg
                                amountFocused = false
                            } label: {
                                VStack(spacing: 4) {
                                    Image(systemName: drink.systemImage).font(.title3)
                                    Text(drink.name)
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(2)
                                        .multilineTextAlignment(.center)
                                        .minimumScaleFactor(0.85)
                                    Text(milligrams(drink.caffeineMg))
                                        .font(.caption2)
                                        .foregroundStyle(isSelected ? .white.opacity(0.9) : .secondary)
                                }
                                .frame(maxWidth: .infinity, minHeight: 84)
                                .padding(.horizontal, 4)
                                .foregroundStyle(isSelected ? .white : .primary)
                                .background(isSelected ? AnyShapeStyle(GoSwiftPalette.button) : AnyShapeStyle(.fill.tertiary),
                                            in: .rect(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("\(drink.name), \(milligrams(drink.caffeineMg))"))
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                } header: {
                    Text("Drink")
                } footer: {
                    Text("Typical amounts. Check the label for yours, and enter it below.")
                }

                Section {
                    HStack {
                        TextField("Caffeine", value: $mg, format: .number)
                            .keyboardType(.numberPad)
                            .focused($amountFocused)
                        Text("mg").foregroundStyle(.secondary)
                    }
                    DatePicker("Time", selection: $date, in: ...Date.now)
                } header: {
                    Text("Amount")
                }

                if let amount, amount > 0 {
                    Section("If You Have It") {
                        impact(amount: amount, settings: settings)
                    }
                }
            }
            .navigationTitle("Log Caffeine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log") {
                        guard let amount, amount > 0 else { return }
                        let source = selected?.name ?? String(localized: "Caffeine")
                        store.log(Intake(kind: .caffeine, amount: amount, date: date, source: source))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled((amount ?? 0) <= 0)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { amountFocused = false }
                }
            }
        }
    }

    /// Shows today's total and the sleep-ready time with this drink added.
    private func impact(amount: Double, settings: CaffeineSettings) -> some View {
        let candidate = Intake(kind: .caffeine, amount: amount, date: date, source: "")
        let withDrink = store.intakes + [candidate]
        let todayTotal = DayTotals(day: .now, intakes: withDrink).caffeineMg
        let ready = Caffeine.sleepReady(withDrink, at: max(date, .now), settings: settings)
        return VStack(alignment: .leading, spacing: 8) {
            LabeledContent("Today's Total") {
                Text("\(milligrams(todayTotal)) of \(milligrams(settings.dailyLimitMg))")
                    .foregroundStyle(todayTotal > settings.dailyLimitMg ? .red : .secondary)
            }
            LabeledContent("Sleep-Ready") {
                if let ready {
                    Text(ready, format: .dateTime.hour().minute())
                } else {
                    Text("Now")
                }
            }
            if todayTotal > settings.dailyLimitMg {
                Label("This goes over your daily limit.", systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }
}

// MARK: - Log rows

/// One logged drink: icon, name, time and amount.
public struct IntakeRow: View {
    @AppStorage(GoSwiftSettingsKeys.volumeUnit) private var unitRaw = VolumeUnit.localeDefault.rawValue
    let intake: Intake
    var showsDay: Bool

    public init(_ intake: Intake, showsDay: Bool = false) {
        self.intake = intake
        self.showsDay = showsDay
    }

    private var unit: VolumeUnit { VolumeUnit(rawValue: unitRaw) ?? .milliliters }

    public var body: some View {
        HStack(spacing: 12) {
            Image(systemName: intake.kind == .water ? "drop.fill" : "cup.and.heat.waves.fill")
                .font(.title3)
                .foregroundStyle(intake.kind == .water ? GoSwiftPalette.water : GoSwiftPalette.caffeine)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(intake.source).font(.body.weight(.medium))
                Text(intake.date, format: showsDay ? .dateTime.weekday().hour().minute() : .dateTime.hour().minute())
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text(intake.kind == .water ? unit.format(intake.amount) : milligrams(intake.amount))
                .font(.body.monospacedDigit())
        }
        .accessibilityElement(children: .combine)
    }
}
