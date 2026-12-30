import LocalAuthentication
import SwiftUI
import JournalModel
import JournalData

/// Face ID, Touch ID or the device passcode.
public enum DeviceUnlock {
    /// What the device offers, for labels. `nil` if no passcode is set.
    public static var method: String? {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { return nil }
        switch context.biometryType {
        case .faceID: return String(localized: "Face ID")
        case .touchID: return String(localized: "Touch ID")
        case .opticID: return String(localized: "Optic ID")
        default: return String(localized: "Passcode")
        }
    }

    /// Asks the owner to unlock. Falls back to the passcode if biometrics fail.
    public static func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}

public struct SettingsScreen: View {
    @Environment(JournalStore.self) private var store
    @AppStorage(JournalSettingsKeys.requiresUnlock) private var requiresUnlock = false
    @State private var confirmingDelete = false

    public init() {}

    public var body: some View {
        let stats = JournalStats(entries: store.entries)
        let method = DeviceUnlock.method
        Form {
            Section {
                Toggle(isOn: Binding(
                    get: { requiresUnlock },
                    set: { newValue in
                        // Prove it works before turning it on, so nobody locks themselves out.
                        Task {
                            if newValue {
                                requiresUnlock = await DeviceUnlock.authenticate(reason: String(localized: "Lock your journal"))
                            } else {
                                requiresUnlock = false
                            }
                        }
                    }
                )) {
                    Text("Require \(method ?? String(localized: "Face ID"))")
                }
                .disabled(method == nil && !requiresUnlock)
            } header: {
                Text("Privacy")
            } footer: {
                Text(method == nil
                     ? "Set a passcode on this iPhone to lock your journal."
                     : "Your journal locks when you leave the app, and its preview is hidden in the app switcher.")
            }

            Section("This Month") {
                LabeledContent("Entries", value: stats.entriesThisMonth.formatted())
                LabeledContent("Days Written", value: stats.daysWrittenThisMonth.formatted())
            }

            Section("All Time") {
                LabeledContent("Entries", value: stats.totalEntries.formatted())
                LabeledContent("Words", value: stats.totalWords.formatted())
            }

            Section {
                Button("Delete All Entries", role: .destructive) { confirmingDelete = true }
                    .disabled(store.entries.isEmpty)
                    .confirmationDialog("Delete all entries and photos?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                        Button("Delete All", role: .destructive) { store.deleteAll() }
                    } message: {
                        Text("This can't be undone.")
                    }
            } footer: {
                Text("Entries and photos are stored only on this iPhone. Journal has no account, no servers and no analytics.")
            }

            if let error = store.lastError {
                Section("Problem") {
                    Text(error).foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("Settings")
    }
}

#Preview {
    NavigationStack { SettingsScreen() }
        .environment(JournalStore.preview())
}
