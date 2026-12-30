import SwiftUI
import PhotoDoMobile

/// Thin app shell: all screens live in the PhotoDo Swift package.
@main
struct PhotoDoApp: App {
    var body: some Scene {
        WindowGroup {
            PhotoDoRootView()
        }
    }
}
