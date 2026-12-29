import SwiftUI
import JournalMobile

/// Thin app shell: all screens live in the Journal Swift package.
@main
struct JournalApp: App {
    var body: some Scene {
        WindowGroup {
            JournalRootView()
        }
    }
}
