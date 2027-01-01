import SwiftUI
import SeaCatzModel
import SeaCatzData
import SeaCatzUI
import SeaCatzConditions
import SeaCatzForecast
import SeaCatzSpots
import SeaCatzSafety
import SeaCatzSettings

/// Conditions, Forecast, Spots, Safety and Settings tabs.
public struct SeaCatzRootView: View {
    enum Section: String, Hashable {
        case conditions, forecast, spots, safety, settings
    }

    @State private var store: SpotStore
    @State private var section: Section
    @AppStorage(SeaCatzSettingsKeys.acceptedNotice) private var acceptedNotice = false
    /// Screenshot mode: skips the first-launch notice. Debug builds only.
    private let skipsNotice: Bool

    public init() {
        var store: SpotStore?
        var section = Section.conditions
        var skipsNotice = false
        #if DEBUG
        // Screenshot switches, read from launch arguments or the environment
        // (`simctl launch` passes `SIMCTL_CHILD_` variables). Never in Release builds.
        let environment = ProcessInfo.processInfo.environment
        if environment["SeaCatzSampleData"] == "1" || ProcessInfo.processInfo.arguments.contains("-SeaCatzSampleData") {
            let defaults = UserDefaults(suiteName: "seacatz.samples") ?? .standard
            defaults.removePersistentDomain(forName: "seacatz.samples")
            // `SeaCatzSampleAlert=1` adds a sample alert, to see how alerts look.
            let alert = environment["SeaCatzSampleAlert"] == "1" ? SampleAlertsProvider.smallCraftAdvisory : nil
            store = SpotStore(provider: SampleConditionsProvider(),
                              alertsProvider: SampleAlertsProvider(alert: alert, loadsAttribution: true),
                              defaults: defaults, cacheURL: nil)
            skipsNotice = true
        }
        section = environment["SeaCatzTab"].flatMap(Section.init(rawValue:)) ?? .conditions
        #endif
        _store = State(initialValue: store ?? SpotStore())
        _section = State(initialValue: section)
        self.skipsNotice = skipsNotice
    }

    public var body: some View {
        TabView(selection: $section) {
            Tab("Conditions", systemImage: "water.waves", value: .conditions) {
                NavigationStack {
                    ConditionsScreen { section = .safety }
                }
            }
            Tab("Forecast", systemImage: "chart.xyaxis.line", value: .forecast) {
                NavigationStack { ForecastScreen() }
            }
            Tab("Spots", systemImage: "map.fill", value: .spots) {
                NavigationStack {
                    SpotsScreen { section = .conditions }
                }
            }
            Tab("Safety", systemImage: "exclamationmark.shield.fill", value: .safety) {
                NavigationStack { SafetyScreen() }
            }
            Tab("Settings", systemImage: "gearshape.fill", value: .settings) {
                NavigationStack { SettingsScreen() }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(SeaCatzPalette.sea)
        .environment(store)
        .sheet(isPresented: Binding(get: { !acceptedNotice && !skipsNotice }, set: { _ in })) {
            WelcomeNotice { acceptedNotice = true }
                .interactiveDismissDisabled()
        }
    }
}

/// Shown once on first launch: what SeaCatz does, and what it doesn't.
private struct WelcomeNotice: View {
    let accept: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: "water.waves")
                    .font(.system(size: 56))
                    .foregroundStyle(SeaCatzPalette.sea)
                    .accessibilityHidden(true)
                Text("Welcome to SeaCatz")
                    .font(.largeTitle.bold())
                VStack(alignment: .leading, spacing: 14) {
                    WelcomeRow("See how well wind, waves and current suit your sport, with every reason shown.", systemImage: "checkmark.circle.fill")
                    WelcomeRow("Plan ahead with the 7-day forecast and the best window for your session.", systemImage: "chart.xyaxis.line")
                    WelcomeRow("No account needed. Your spots stay on this device, and location is optional.", systemImage: "lock.fill")
                }
                .font(.body)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Guidance, Not a Safety Check")
                        .font(.headline)
                    Text("SeaCatz shows official alerts where Apple Weather has them, but they don't cover every hazard, and forecasts can be wrong. A good match doesn't mean it's safe. Always check local warnings and conditions, and know your limits.")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(24)
            .padding(.top, 24)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                accept()
            } label: {
                Text("I Understand")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.glassProminent)
            .tint(SeaCatzPalette.button)
            .controlSize(.large)
            .padding()
        }
    }
}

/// A welcome line with its symbol in a fixed-width column, so the text lines up.
private struct WelcomeRow: View {
    let text: String
    let symbol: String

    init(_ text: String, systemImage: String) {
        self.text = text
        self.symbol = systemImage
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: symbol)
                .foregroundStyle(SeaCatzPalette.sea)
                .frame(width: 28)
                .accessibilityHidden(true)
            Text(text)
        }
    }
}

#Preview {
    SeaCatzRootView()
}
