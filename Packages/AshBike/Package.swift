// swift-tools-version: 6.2
// AshBike modules. Dependencies point downward only; features never import each other.
//
//   AshBikeModel    domain types, no frameworks
//   AshBikeData     SwiftData persistence and RideRepository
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
    ],
    dependencies: [
        .package(path: "../Core"),
    ],
    targets: [
        .target(name: "AshBikeModel"),
        .target(name: "AshBikeData", dependencies: ["AshBikeModel"]),
        .target(
            name: "AshBikeHome",
            dependencies: ["AshBikeModel", .product(name: "CoreUI", package: "Core"), .product(name: "CoreUtil", package: "Core")],
            swiftSettings: uiSettings
        ),
        .target(
            name: "AshBikeRides",
            dependencies: ["AshBikeModel", "AshBikeData", .product(name: "CoreUI", package: "Core"), .product(name: "CoreUtil", package: "Core")],
            swiftSettings: uiSettings
        ),
        .target(
            name: "AshBikeSettings",
            dependencies: ["AshBikeModel", .product(name: "CoreUI", package: "Core"), .product(name: "CoreUtil", package: "Core")],
            swiftSettings: uiSettings
        ),
        .target(
            name: "AshBikeMobile",
            dependencies: ["AshBikeData", "AshBikeHome", "AshBikeRides", "AshBikeSettings"],
            swiftSettings: uiSettings
        ),
        .testTarget(name: "AshBikeModelTests", dependencies: ["AshBikeModel"]),
    ]
)
