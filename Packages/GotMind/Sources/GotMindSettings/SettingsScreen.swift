import SwiftUI
import CoreUI
import GotMindModel

/// Settings for Games, Learn and Zen.
public struct SettingsScreen: View {
    @AppStorage(GotMindSettingsKeys.soundEnabled) private var soundEnabled = true
    @AppStorage(GotMindSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(GotMindSettingsKeys.memBloxDifficulty) private var difficulty: MemBloxGame.Difficulty = .easy
    @AppStorage(GotMindSettingsKeys.mindWaveMode) private var mindWaveMode: MindWaveGame.Mode = .classic

    public init() {}

    public var body: some View {
        Form {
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
            Section("Coming Later") {
                NavigationLink("Learn Settings") { ComingSoonView("Learn Settings") }
                NavigationLink("Zen Settings") { ComingSoonView("Zen Settings") }
            }
        }
        .navigationTitle("Settings")
    }
}

#Preview {
    NavigationStack { SettingsScreen() }
}
