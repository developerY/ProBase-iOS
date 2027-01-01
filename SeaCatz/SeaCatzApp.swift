import SwiftUI
import SeaCatzMobile

/// Thin app shell: all screens live in the SeaCatz Swift package.
@main
struct SeaCatzApp: App {
    var body: some Scene {
        WindowGroup {
            SeaCatzRootView()
        }
    }
}
