// swift-tools-version: 6.2
// Seaweed modules. Dependencies point downward only; features never import each other.
//
//   SeaweedModel     money math and domain types, no frameworks
//   SeaweedData      SwiftData persistence and BudgetStore
//   SeaweedUI        shared views: money text, expense entry sheet
//   SeaweedScan      receipt camera, on-device text recognition and Apple Intelligence
//   SeaweedHome      "money left" dashboard and spending pace
//   SeaweedSpending  day-by-day expense list
//   SeaweedBills     recurring bills
//   SeaweedSettings  income and currency
//   SeaweedMobile    tabs and navigation; the app target only imports this
import PackageDescription

let uiSettings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let package = Package(
    name: "Seaweed",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "SeaweedMobile", targets: ["SeaweedMobile"]),
    ],
    targets: [
        .target(name: "SeaweedModel"),
        .target(name: "SeaweedData", dependencies: ["SeaweedModel"]),
        .target(name: "SeaweedUI", dependencies: ["SeaweedModel"], swiftSettings: uiSettings),
        .target(name: "SeaweedScan", dependencies: ["SeaweedModel", "SeaweedUI"], swiftSettings: uiSettings),
        .target(name: "SeaweedHome", dependencies: ["SeaweedModel", "SeaweedData", "SeaweedUI", "SeaweedScan"], swiftSettings: uiSettings),
        .target(name: "SeaweedSpending", dependencies: ["SeaweedModel", "SeaweedData", "SeaweedUI", "SeaweedScan"], swiftSettings: uiSettings),
        .target(name: "SeaweedBills", dependencies: ["SeaweedModel", "SeaweedData", "SeaweedUI"], swiftSettings: uiSettings),
        .target(name: "SeaweedSettings", dependencies: ["SeaweedModel", "SeaweedData", "SeaweedUI"], swiftSettings: uiSettings),
        .target(
            name: "SeaweedMobile",
            dependencies: ["SeaweedModel", "SeaweedData", "SeaweedHome", "SeaweedSpending", "SeaweedBills", "SeaweedSettings"],
            swiftSettings: uiSettings
        ),
        .testTarget(name: "SeaweedModelTests", dependencies: ["SeaweedModel"]),
        .testTarget(name: "SeaweedDataTests", dependencies: ["SeaweedData", "SeaweedModel"]),
        .testTarget(name: "SeaweedScanTests", dependencies: ["SeaweedScan", "SeaweedModel"]),
    ]
)
