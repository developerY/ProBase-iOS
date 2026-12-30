// swift-tools-version: 6.2
// GoSwift modules. Dependencies point downward only; features never import each other.
//
//   GoSwiftModel     intakes, caffeine half-life math, drinks, units, no frameworks
//   GoSwiftData      SwiftData persistence (FuelStore) and optional Apple Health sync
//   GoSwiftUI        shared views: palette, log sheets, amounts
//   GoSwiftToday     caffeine on board, sleep-ready time, water ring, today's log
//   GoSwiftHistory   the last week
//   GoSwiftSettings  limits, half-life, goal, units, Apple Health, disclaimer
//   GoSwiftMobile    tabs; the app target only imports this
import PackageDescription

let uiSettings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let package = Package(
    name: "GoSwift",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "GoSwiftMobile", targets: ["GoSwiftMobile"]),
    ],
    targets: [
        .target(name: "GoSwiftModel"),
        .target(name: "GoSwiftData", dependencies: ["GoSwiftModel"]),
        .target(name: "GoSwiftUI", dependencies: ["GoSwiftModel", "GoSwiftData"], swiftSettings: uiSettings),
        .target(name: "GoSwiftToday", dependencies: ["GoSwiftModel", "GoSwiftData", "GoSwiftUI"], swiftSettings: uiSettings),
        .target(name: "GoSwiftHistory", dependencies: ["GoSwiftModel", "GoSwiftData", "GoSwiftUI"], swiftSettings: uiSettings),
        .target(name: "GoSwiftSettings", dependencies: ["GoSwiftModel", "GoSwiftData", "GoSwiftUI"], swiftSettings: uiSettings),
        .target(
            name: "GoSwiftMobile",
            dependencies: ["GoSwiftModel", "GoSwiftData", "GoSwiftUI", "GoSwiftToday", "GoSwiftHistory", "GoSwiftSettings"],
            swiftSettings: uiSettings
        ),
        .testTarget(name: "GoSwiftModelTests", dependencies: ["GoSwiftModel"]),
        .testTarget(name: "GoSwiftDataTests", dependencies: ["GoSwiftData", "GoSwiftModel"]),
    ]
)
