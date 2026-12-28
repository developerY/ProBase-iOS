//
//  AshBikeApp.swift
//  AshBike
//
//  Created by Developer on 12/28/26.
//

import SwiftUI
import AshBikeMobile

/// Thin app shell: all screens live in the AshBike Swift package.
@main
struct AshBikeApp: App {
    var body: some Scene {
        WindowGroup {
            AshBikeRootView()
        }
    }
}
