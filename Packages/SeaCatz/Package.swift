// swift-tools-version: 6.2
// SeaCatz modules. Dependencies point downward only; features never import each other.
//
//   SeaCatzModel       spots, sports, rule book, conditions, assessment engine, units; Foundation only
//   SeaCatzData        Open-Meteo client, saved spots, settings keys, cached reports, location
//   SeaCatzUI          shared views: palette, verdict badge, condition cards, sport picker
//   SeaCatzConditions  the dashboard: sport match, condition cards, the reasons behind a match
//   SeaCatzForecast    24-hour, 3-day and 7-day charts and the hour-by-hour timeline
//   SeaCatzSpots       map, place search and saved spots
//   SeaCatzSafety      warning status, what to check, prep checklists
//   SeaCatzSettings    units, default sport, data source, clearing data, disclaimer
//   SeaCatzMobile      tabs; the app target only imports this
import PackageDescription

let uiSettings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let package = Package(
    name: "SeaCatz",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "SeaCatzMobile", targets: ["SeaCatzMobile"]),
    ],
    targets: [
        .target(name: "SeaCatzModel"),
        .target(name: "SeaCatzData", dependencies: ["SeaCatzModel"]),
        .target(name: "SeaCatzUI", dependencies: ["SeaCatzModel", "SeaCatzData"], swiftSettings: uiSettings),
        .target(name: "SeaCatzConditions", dependencies: ["SeaCatzModel", "SeaCatzData", "SeaCatzUI"], swiftSettings: uiSettings),
        .target(name: "SeaCatzForecast", dependencies: ["SeaCatzModel", "SeaCatzData", "SeaCatzUI"], swiftSettings: uiSettings),
        .target(name: "SeaCatzSpots", dependencies: ["SeaCatzModel", "SeaCatzData", "SeaCatzUI"], swiftSettings: uiSettings),
        .target(name: "SeaCatzSafety", dependencies: ["SeaCatzModel", "SeaCatzData", "SeaCatzUI"], swiftSettings: uiSettings),
        .target(name: "SeaCatzSettings", dependencies: ["SeaCatzModel", "SeaCatzData", "SeaCatzUI"], swiftSettings: uiSettings),
        .target(
            name: "SeaCatzMobile",
            dependencies: [
                "SeaCatzModel", "SeaCatzData", "SeaCatzUI", "SeaCatzConditions", "SeaCatzForecast",
                "SeaCatzSpots", "SeaCatzSafety", "SeaCatzSettings",
            ],
            swiftSettings: uiSettings
        ),
        .testTarget(name: "SeaCatzModelTests", dependencies: ["SeaCatzModel"]),
        .testTarget(name: "SeaCatzDataTests", dependencies: ["SeaCatzData", "SeaCatzModel"]),
    ]
)
