import SwiftUI
import CoreUI
import GotMindModel
import GotMindData

/// Settings for Games, Zen and Learn, plus privacy and deleting data.
///
/// Expects `ScoreRepository`, `ZenRepository` and `LearnRepository` in the environment.
public struct SettingsScreen: View {
    /// `true` when the saved data couldn't be opened and nothing new will be kept.
    private let isTemporary: Bool

    @AppStorage(GotMindSettingsKeys.soundEnabled) private var soundEnabled = true
    @AppStorage(GotMindSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(GotMindSettingsKeys.memBloxDifficulty) private var difficulty: MemBloxGame.Difficulty = .easy
    @AppStorage(GotMindSettingsKeys.mindWaveMode) private var mindWaveMode: MindWaveGame.Mode = .classic

    @Environment(ScoreRepository.self) private var scores
    @Environment(ZenRepository.self) private var zen
    @Environment(LearnRepository.self) private var learn
    @State private var confirmingDelete = false

    private static let privacyPolicy = URL(string: "https://github.com/developerY/ProBase-iOS/blob/main/docs/gotmind/PrivacyPolicy.md")

    public init(isTemporary: Bool = false) {
        self.isTemporary = isTemporary
    }

    public var body: some View {
        Form {
            if isTemporary {
                Section {
                    Label {
                        Text("GotMind couldn't open your saved data, so anything new won't be kept after you close the app. Your saved data hasn't been deleted. Restart GotMind to try again.")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }

            Section {
                Toggle("Sound", isOn: $soundEnabled)
                Toggle("Haptics", isOn: $hapticsEnabled)
            } header: {
                Text("General")
            } footer: {
                Text("Game sounds follow the Ring/Silent switch.")
            }

            Section("Games") {
                Picker("MemBlox Difficulty", selection: $difficulty) {
                    ForEach(MemBloxGame.Difficulty.allCases) { Text($0.title).tag($0) }
                }
                Picker("MindWave Mode", selection: $mindWaveMode) {
                    ForEach(MindWaveGame.Mode.allCases) { Text($0.title).tag($0) }
                }
            }

            Section {
                Label("Scores, Zen sessions and learning progress stay on this device.", systemImage: "lock.shield")
                Label("No accounts, no ads and no analytics.", systemImage: "eye.slash")
                if let privacyPolicy = Self.privacyPolicy {
                    Link(destination: privacyPolicy) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
            } header: {
                Text("Privacy")
            }

            Section {
                Button("Delete All Data", role: .destructive) { confirmingDelete = true }
                    .confirmationDialog("Delete all GotMind data?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                        Button("Delete All Data", role: .destructive) {
                            scores.clearAll()
                            zen.deleteAll()
                            learn.deleteAll()
                        }
                    } message: {
                        Text("This deletes your scores, Zen history and learning progress. It can't be undone.")
                    }
            } footer: {
                Text("Deletes every game score, Zen session and lesson you've finished or saved. Your settings stay. Deleting the app also deletes everything.")
            }
        }
        .navigationTitle("Settings")
    }
}

#Preview {
    NavigationStack { SettingsScreen() }
        .environment(ScoreRepository.preview())
        .environment(ZenRepository.preview())
        .environment(LearnRepository.preview())
}
