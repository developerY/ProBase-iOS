// swift-tools-version: 6.2
// KoColor modules. Dependencies point downward only; features never import each other.
//
//   KoColorModel     items, expiry, color science and harmony, no frameworks
//   KoColorData      SwiftData persistence and VanityStore
//   KoColorUI        shared views: swatches, photos, camera, color extraction
//   KoColorVanity    the collection: list, item detail and editor
//   KoColorMatch     pick a color from a photo and find what goes with it
//   KoColorSettings  totals, data and privacy
//   KoColorMobile    tabs; the app target only imports this
import PackageDescription

let uiSettings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let package = Package(
    name: "KoColor",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "KoColorMobile", targets: ["KoColorMobile"]),
    ],
    targets: [
        .target(name: "KoColorModel"),
        .target(name: "KoColorData", dependencies: ["KoColorModel"]),
        .target(name: "KoColorUI", dependencies: ["KoColorModel", "KoColorData"], swiftSettings: uiSettings),
        .target(name: "KoColorVanity", dependencies: ["KoColorModel", "KoColorData", "KoColorUI"], swiftSettings: uiSettings),
        .target(name: "KoColorMatch", dependencies: ["KoColorModel", "KoColorData", "KoColorUI"], swiftSettings: uiSettings),
        .target(name: "KoColorSettings", dependencies: ["KoColorModel", "KoColorData", "KoColorUI"], swiftSettings: uiSettings),
        .target(
            name: "KoColorMobile",
            dependencies: ["KoColorModel", "KoColorData", "KoColorVanity", "KoColorMatch", "KoColorSettings"],
            swiftSettings: uiSettings
        ),
        .testTarget(name: "KoColorModelTests", dependencies: ["KoColorModel"]),
        .testTarget(name: "KoColorDataTests", dependencies: ["KoColorData", "KoColorModel"]),
    ]
)
