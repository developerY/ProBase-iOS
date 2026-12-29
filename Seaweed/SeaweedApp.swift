import SwiftUI
import SeaweedMobile

/// Thin app shell: all screens live in the Seaweed Swift package.
@main
struct SeaweedApp: App {
    var body: some Scene {
        WindowGroup {
            SeaweedRootView()
        }
    }
}
