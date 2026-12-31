// swift-tools-version: 6.2
// AshBike modules. Dependencies point downward only; features never import each other.
//
//   AshBikeModel    domain types, no frameworks
//   AshBikeData     SwiftData persistence and RideRepository
//   AshBikeLiveActivity  Live Activity attributes and widget UI (shared with the widget extension)
//   AshBikeUI       shared AshBike components: speed gauge, route map
//   AshBikeTracking GPS ride recording, Apple Health workout, Live Activity updates
//   AshBikeHome     ride dashboard
//   AshBikeRides    ride history and detail
//   AshBikeSettings preferences
//   AshBikeMobile   root navigation; the app target only imports this
import PackageDescription

let uiSettings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let package = Package(
    name: "AshBike",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "AshBikeMobile", targets: ["AshBikeMobile"]),
        .library(name: "AshBikeLiveActivity", targets: ["AshBikeLiveActivity"]),
    ],
    dependencies: [
        .package(path: "../Core"),
    ],
    targets: [
        .target(name: "AshBikeModel"),
        .target(name: "AshBikeData", dependencies: ["AshBikeModel"]),
        .target(
            name: "AshBikeLiveActivity",
            dependencies: [.product(name: "CoreUtil", package: "Core")]
        ),
        .target(
            name: "AshBikeUI",
            dependencies: ["AshBikeModel", .product(name: "CoreUI", package: "Core"), .product(name: "CoreUtil", package: "Core")],
            swiftSettings: uiSettings
        ),
        .target(
            name: "AshBikeTracking",
            dependencies: ["AshBikeModel", "AshBikeData", "AshBikeLiveActivity", .product(name: "CoreUtil", package: "Core")]
        ),
        .target(
            name: "AshBikeHome",
            dependencies: ["AshBikeModel", "AshBikeTracking", "AshBikeUI", .product(name: "CoreUI", package: "Core"), .product(name: "CoreUtil", package: "Core")],
            swiftSettings: uiSettings
        ),
        .target(
            name: "AshBikeRides",
            dependencies: ["AshBikeModel", "AshBikeData", "AshBikeUI", .product(name: "CoreUI", package: "Core"), .product(name: "CoreUtil", package: "Core")],
            swiftSettings: uiSettings
        ),
        .target(
            name: "AshBikeSettings",
            dependencies: ["AshBikeModel", "AshBikeData", .product(name: "CoreUI", package: "Core"), .product(name: "CoreUtil", package: "Core")],
            swiftSettings: uiSettings
        ),
        .target(
            name: "AshBikeMobile",
            dependencies: ["AshBikeData", "AshBikeTracking", "AshBikeHome", "AshBikeRides", "AshBikeSettings"],
            swiftSettings: uiSettings
        ),
        .testTarget(name: "AshBikeModelTests", dependencies: ["AshBikeModel"]),
        .testTarget(name: "AshBikeDataTests", dependencies: ["AshBikeData", "AshBikeModel"]),
    ]
)
