// swift-tools-version: 6.2
// Shared foundation modules used by every ProBase iOS app.
import PackageDescription

let package = Package(
    name: "Core",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "CoreUtil", targets: ["CoreUtil"]),
        .library(name: "CoreUI", targets: ["CoreUI"]),
    ],
    targets: [
        // Pure helpers (formatting, units). No UI, no app knowledge.
        .target(name: "CoreUtil"),
        // Reusable SwiftUI components shared across apps.
        .target(
            name: "CoreUI",
            dependencies: ["CoreUtil"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(name: "CoreUtilTests", dependencies: ["CoreUtil"]),
    ]
)
