import SwiftUI
import GoSwiftModel
import GoSwiftData
import GoSwiftUI
import GoSwiftToday
import GoSwiftHistory
import GoSwiftSettings

/// Today, History and Settings tabs, with the water and caffeine buttons floating over them.
public struct GoSwiftRootView: View {
    enum Section: String, Hashable {
        case today, history, settings
    }

    @State private var store: FuelStore
    @State private var section: Section
    @State private var sheet: LogSheet?
    @AppStorage(GoSwiftSettingsKeys.healthSync) private var healthSync = false
    @AppStorage(GoSwiftSettingsKeys.acceptedDisclaimer) private var acceptedDisclaimer = false
    @State private var healthProblem: String?
    /// Screenshot mode: skips the first-launch notice. Debug builds only.
    private let skipsNotice: Bool

    public init() {
        var store: FuelStore?
        var section = Section.today
        var skipsNotice = false
        #if DEBUG
        // Screenshot switches, read from launch arguments or the environment
        // (`simctl launch` passes `SIMCTL_CHILD_` variables). Never in Release builds.
        let environment = ProcessInfo.processInfo.environment
        if environment["GoSwiftSampleData"] == "1" || ProcessInfo.processInfo.arguments.contains("-GoSwiftSampleData") {
            store = FuelStore.sample()
            skipsNotice = true
        }
        section = environment["GoSwiftTab"].flatMap(Section.init(rawValue:)) ?? .today
        #endif
        _store = State(initialValue: store ?? FuelStore())
        _section = State(initialValue: section)
        self.skipsNotice = skipsNotice
    }

    public var body: some View {
        TabView(selection: $section) {
            Tab("Today", systemImage: "bolt.heart.fill", value: .today) {
                NavigationStack {
                    TodayScreen()
                        .safeAreaInset(edge: .bottom) { QuickLogBar(sheet: $sheet) }
                }
            }
            Tab("History", systemImage: "chart.bar.fill", value: .history) {
                NavigationStack {
                    HistoryScreen()
                        .safeAreaInset(edge: .bottom) { QuickLogBar(sheet: $sheet) }
                }
            }
            Tab("Settings", systemImage: "gearshape.fill", value: .settings) {
                NavigationStack { SettingsScreen() }
            }
        }
        .logSheet($sheet)
        .environment(store)
        .task(id: healthSync) { await applyHealthSync() }
        .sheet(isPresented: Binding(get: { !acceptedDisclaimer && !skipsNotice }, set: { _ in })) {
            WellnessNotice { acceptedDisclaimer = true }
                .interactiveDismissDisabled()
        }
        .alert("Apple Health", isPresented: Binding(get: { healthProblem != nil }, set: { if !$0 { healthProblem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(healthProblem ?? "")
        }
        .alert(store.problem == .couldNotOpen ? "Couldn't Open Your Log" : "Couldn't Save",
               isPresented: Binding(get: { store.problem != nil }, set: { if !$0 { store.problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.problem == .couldNotOpen
                 ? "GoSwift couldn't open the drinks saved on this device. They haven't been deleted. Until you restart GoSwift, anything new won't be kept. If this keeps happening, email Developer@ZoeWave.com."
                 : "Your last change couldn't be saved. Your device may be low on storage.")
        }
    }

    /// Turns Apple Health sync on or off. Asks for permission the first time it's turned on.
    private func applyHealthSync() async {
        guard healthSync, AppleHealthSync.isAvailable else {
            store.health = nil
            return
        }
        let health = AppleHealthSync()
        do {
            try await health.requestAccess()
            store.health = health
        } catch {
            store.health = nil
            healthSync = false
            healthProblem = error.localizedDescription
        }
    }
}

/// Shown once on first launch: what GoSwift is, and what it isn't.
private struct WellnessNotice: View {
    let accept: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: "bolt.heart.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
                Text("Welcome to GoSwift")
                    .font(.largeTitle.bold())
                VStack(alignment: .leading, spacing: 14) {
                    Label("Log caffeine and water in a tap.", systemImage: "hand.tap.fill")
                    Label("See roughly how much caffeine is still in your body, and when it should be low enough for sleep.", systemImage: "moon.zzz.fill")
                    Label("Your log stays on this device. Saving to Apple Health is optional.", systemImage: "lock.fill")
                }
                .font(.body)
                Text("GoSwift is for general wellness. Its estimates use a simple model and aren't medical advice. If you're pregnant, take medicine or have a heart condition, ask your doctor about caffeine.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
            .padding(.top, 24)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                accept()
            } label: {
                Text("Get Started")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.glassProminent)
            .tint(GoSwiftPalette.button)
            .controlSize(.large)
            .padding()
        }
    }
}

#Preview {
    GoSwiftRootView()
}
