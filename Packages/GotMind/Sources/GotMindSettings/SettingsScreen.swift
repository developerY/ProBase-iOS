import SwiftUI
import CoreUI

/// Settings for Games, Learn and Zen.
public struct SettingsScreen: View {
    @AppStorage("gotmind.soundEnabled") private var soundEnabled = true
    @AppStorage("gotmind.hapticsEnabled") private var hapticsEnabled = true

    public init() {}

    public var body: some View {
        Form {
            Section("General") {
                Toggle("Sound", isOn: $soundEnabled)
                Toggle("Haptics", isOn: $hapticsEnabled)
            }
            Section("Coming Later") {
                NavigationLink("Game Settings") { ComingSoonView("Game Settings") }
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
