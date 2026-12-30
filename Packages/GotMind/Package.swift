// swift-tools-version: 6.2
// GotMind modules. Dependencies point downward only; features never import each other.
//
//   GotMindModel     domain types, no frameworks
//   GotMindData      SwiftData persistence and ScoreRepository
//   GotMindGames     game picker and leaderboard
//   GotMindLearn     learning hub
//   GotMindCalm      Zen: breathing, meditations, soundscapes, quiet time, mindfulness, progress
//   GotMindSettings  preferences
//   GotMindMobile    front page and navigation; the app target only imports this
import PackageDescription

let uiSettings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]
let coreUI: Target.Dependency = .product(name: "CoreUI", package: "Core")

let package = Package(
    name: "GotMind",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "GotMindMobile", targets: ["GotMindMobile"]),
    ],
    dependencies: [
        .package(path: "../Core"),
    ],
    targets: [
        .target(name: "GotMindModel"),
        .target(name: "GotMindData", dependencies: ["GotMindModel"]),
        .target(name: "GotMindGames", dependencies: ["GotMindModel", "GotMindData", coreUI], swiftSettings: uiSettings),
        .target(name: "GotMindLearn", dependencies: ["GotMindModel", coreUI], swiftSettings: uiSettings),
        .target(name: "GotMindCalm", dependencies: ["GotMindModel", "GotMindData", coreUI], swiftSettings: uiSettings),
        .target(name: "GotMindSettings", dependencies: ["GotMindModel", coreUI], swiftSettings: uiSettings),
        .target(
            name: "GotMindMobile",
            dependencies: ["GotMindModel", "GotMindData", "GotMindGames", "GotMindLearn", "GotMindCalm", "GotMindSettings"],
            swiftSettings: uiSettings
        ),
        .testTarget(name: "GotMindDataTests", dependencies: ["GotMindData", "GotMindModel"]),
        .testTarget(name: "GotMindModelTests", dependencies: ["GotMindModel"]),
    ]
)
