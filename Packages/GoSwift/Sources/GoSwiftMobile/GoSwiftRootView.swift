import SwiftUI
import GoSwiftModel
import GoSwiftData
import GoSwiftUI
import GoSwiftToday
import GoSwiftHistory
import GoSwiftSettings

/// Today, History and Settings tabs, with the water and caffeine buttons floating over them.
public struct GoSwiftRootView: View {
    @State private var store = FuelStore()
    @State private var sheet: LogSheet?
    @AppStorage(GoSwiftSettingsKeys.healthSync) private var healthSync = false
    @AppStorage(GoSwiftSettingsKeys.acceptedDisclaimer) private var acceptedDisclaimer = false
    @State private var healthProblem: String?

    public init() {}

    public var body: some View {
        TabView {
            Tab("Today", systemImage: "bolt.heart.fill") {
                NavigationStack {
                    TodayScreen()
                        .safeAreaInset(edge: .bottom) { QuickLogBar(sheet: $sheet) }
                }
            }
            Tab("History", systemImage: "chart.bar.fill") {
                NavigationStack {
                    HistoryScreen()
                        .safeAreaInset(edge: .bottom) { QuickLogBar(sheet: $sheet) }
                }
            }
            Tab("Settings", systemImage: "gearshape.fill") {
                NavigationStack { SettingsScreen() }
            }
        }
        .logSheet($sheet)
        .environment(store)
        .task(id: healthSync) { await applyHealthSync() }
        .sheet(isPresented: Binding(get: { !acceptedDisclaimer }, set: { _ in })) {
            WellnessNotice { acceptedDisclaimer = true }
                .interactiveDismissDisabled()
        }
        .alert("Apple Health", isPresented: Binding(get: { healthProblem != nil }, set: { if !$0 { healthProblem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(healthProblem ?? "")
        }
        .overlay(alignment: .top) {
            if let error = store.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .padding(10)
                    .glassEffect(.regular.tint(.red.opacity(0.3)), in: .capsule)
                    .padding()
            }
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
                    Label("Your log stays on this iPhone. Saving to Apple Health is optional.", systemImage: "lock.fill")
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
