import SwiftUI
import KoColorMobile

/// Thin app shell: all screens live in the KoColor Swift package.
@main
struct KoColorApp: App {
    var body: some Scene {
        WindowGroup {
            KoColorRootView()
        }
    }
}
