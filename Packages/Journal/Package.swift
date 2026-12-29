// swift-tools-version: 6.2
// Journal modules. Dependencies point downward only; features never import each other.
//
//   JournalModel     entries, moods, prompts and "On This Day", no frameworks
//   JournalData      SwiftData persistence and JournalStore
//   JournalEntries   timeline, entry detail, editor, photos and search
//   JournalSettings  Face ID lock and about
//   JournalMobile    tabs and the privacy lock; the app target only imports this
import PackageDescription

let uiSettings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let package = Package(
    name: "Journal",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "JournalMobile", targets: ["JournalMobile"]),
    ],
    targets: [
        .target(name: "JournalModel"),
        .target(name: "JournalData", dependencies: ["JournalModel"]),
        .target(name: "JournalEntries", dependencies: ["JournalModel", "JournalData"], swiftSettings: uiSettings),
        .target(name: "JournalSettings", dependencies: ["JournalModel", "JournalData"], swiftSettings: uiSettings),
        .target(
            name: "JournalMobile",
            dependencies: ["JournalModel", "JournalData", "JournalEntries", "JournalSettings"],
            swiftSettings: uiSettings
        ),
        .testTarget(name: "JournalModelTests", dependencies: ["JournalModel"]),
        .testTarget(name: "JournalDataTests", dependencies: ["JournalData", "JournalModel"]),
    ]
)
