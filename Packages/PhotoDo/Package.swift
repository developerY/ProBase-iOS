// swift-tools-version: 6.2
// PhotoDo modules. Dependencies point downward only; features never import each other.
//
//   PhotoDoModel     projects, tasks, photos, budgets and templates, no frameworks
//   PhotoDoData      SwiftData persistence and PhotoDoStore
//   PhotoDoUI        shared views: camera, photo thumbnails, money
//   PhotoDoProjects  home dashboard, project list, project detail and editors
//   PhotoDoSettings  categories, data and privacy
//   PhotoDoMobile    tabs; the app target only imports this
import PackageDescription

let uiSettings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let package = Package(
    name: "PhotoDo",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "PhotoDoMobile", targets: ["PhotoDoMobile"]),
    ],
    targets: [
        .target(name: "PhotoDoModel"),
        .target(name: "PhotoDoData", dependencies: ["PhotoDoModel"]),
        .target(name: "PhotoDoUI", dependencies: ["PhotoDoModel", "PhotoDoData"], swiftSettings: uiSettings),
        .target(name: "PhotoDoProjects", dependencies: ["PhotoDoModel", "PhotoDoData", "PhotoDoUI"], swiftSettings: uiSettings),
        .target(name: "PhotoDoSettings", dependencies: ["PhotoDoModel", "PhotoDoData", "PhotoDoUI"], swiftSettings: uiSettings),
        .target(
            name: "PhotoDoMobile",
            dependencies: ["PhotoDoModel", "PhotoDoData", "PhotoDoProjects", "PhotoDoSettings"],
            swiftSettings: uiSettings
        ),
        .testTarget(name: "PhotoDoModelTests", dependencies: ["PhotoDoModel"]),
        .testTarget(name: "PhotoDoDataTests", dependencies: ["PhotoDoData", "PhotoDoModel"]),
    ]
)
