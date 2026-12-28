//
//  GotMindApp.swift
//  GotMind
//
//  Created by Developer on 12/28/26.
//

import SwiftUI
import GotMindMobile

/// Thin app shell: all screens live in the GotMind Swift package.
@main
struct GotMindApp: App {
    var body: some Scene {
        WindowGroup {
            GotMindRootView()
        }
    }
}
