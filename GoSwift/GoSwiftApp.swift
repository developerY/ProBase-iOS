import SwiftUI
import GoSwiftMobile

/// Thin app shell: all screens live in the GoSwift Swift package.
@main
struct GoSwiftApp: App {
    var body: some Scene {
        WindowGroup {
            GoSwiftRootView()
        }
    }
}
