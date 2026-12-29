import SwiftUI
import JournalModel
import JournalData
import JournalEntries
import JournalSettings

/// The app's tabs and privacy lock. Owns the single `JournalStore`.
public struct JournalRootView: View {
    @State private var store: JournalStore
    @AppStorage(JournalSettingsKeys.requiresUnlock) private var requiresUnlock = false
    @State private var locked = UserDefaults.standard.bool(forKey: JournalSettingsKeys.requiresUnlock)
    @State private var authenticating = false
    @Environment(\.scenePhase) private var scenePhase

    public init() {
        _store = State(initialValue: JournalStore())
    }

    init(store: JournalStore) {
        _store = State(initialValue: store)
        _locked = State(initialValue: false)
    }

    public var body: some View {
        TabView {
            Tab("Journal", systemImage: "book.closed.fill") {
                NavigationStack { TimelineScreen() }
            }
            Tab("Photos", systemImage: "photo.on.rectangle") {
                NavigationStack { PhotosScreen() }
            }
            Tab("Settings", systemImage: "gearshape.fill") {
                NavigationStack { SettingsScreen() }
            }
            Tab(role: .search) {
                NavigationStack { SearchScreen() }
            }
        }
        .environment(store)
        // Hide entries in the app switcher and until unlocked.
        .overlay {
            if requiresUnlock && (locked || scenePhase != .active) {
                LockScreen(showsButton: locked && !authenticating) {
                    Task { await unlock() }
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: locked)
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .background where requiresUnlock:
                locked = true
            case .active where locked && !authenticating:
                // Face ID itself makes the app briefly inactive, so only ask once at a time.
                Task { await unlock() }
            default:
                break
            }
        }
    }

    private func unlock() async {
        guard !authenticating else { return }
        authenticating = true
        if await DeviceUnlock.authenticate(reason: String(localized: "Unlock your journal")) {
            locked = false
        }
        authenticating = false
    }
}

private struct LockScreen: View {
    let showsButton: Bool
    let unlock: () -> Void

    var body: some View {
        ZStack {
            Rectangle().fill(.background).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Color.accentColor)
                Text("Journal Is Locked")
                    .font(.title2.bold())
                Button(action: unlock) {
                    Text("Unlock with \(DeviceUnlock.method ?? String(localized: "Passcode"))")
                        .padding(.horizontal, 8)
                }
                .buttonStyle(.glassProminent)
                .tint(JournalPalette.button)
                .controlSize(.large)
                .opacity(showsButton ? 1 : 0)
                .disabled(!showsButton)
            }
            .padding()
        }
        .accessibilityAddTraits(.isModal)
    }
}

#Preview {
    JournalRootView(store: .preview())
}
