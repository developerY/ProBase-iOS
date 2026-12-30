# ProBase iOS

Native iOS apps built with Swift, SwiftUI, SwiftData and Swift concurrency. Each app is designed for Apple platforms first; there is no shared code with other platforms.

| App | Bundle ID | Status |
|---|---|---|
| AshBike | `com.zoewave.probase.ashbike` | GPS ride tracking with Apple Health workouts and a Live Activity, live map and speed gauge, ride history with route map and charts, settings |
| GotMind | `com.zoewave.probase.gotmind` | Front page, games and leaderboard, Learn, Zen and settings |
| KoColor | `com.zoewave.probase.kocolor` | Beauty and wardrobe: expiry from the open-jar date with a Use First list, cost per use, colors read from photos, and matching what you own to any color |
| Seaweed | `com.zoewave.probase.seaweed` | Honest budgeting: bills come off income first, so Home shows the money you can really spend, with spending pace, chart, needs and wants, receipt scanning with on-device Apple Intelligence, bills and settings |

Requirements: Xcode 27, iOS 26 or later.

## Layout

```
ProBase.xcodeproj     Xcode project (app targets only)
AshBike/              AshBike app target: @main entry point and assets
GotMind/              GotMind app target: @main entry point and assets
KoColor/              KoColor app target: @main entry point and assets
Seaweed/              Seaweed app target: @main entry point and assets
Packages/
├── Core/             CoreUtil (formatting, units), CoreUI (shared SwiftUI components)
├── AshBike/          AshBikeModel → AshBikeData, AshBikeTracking, AshBikeUI → Home / Rides / Settings → AshBikeMobile
├── GotMind/          GotMindModel → GotMindData → Games / Learn / Calm / Settings → GotMindMobile
├── KoColor/          KoColorModel → KoColorData, KoColorUI → Vanity / Match / Settings → KoColorMobile
└── Seaweed/          SeaweedModel → SeaweedData, SeaweedUI, SeaweedScan → Home / Spending / Bills / Settings → SeaweedMobile
```

### Rules

- **App targets stay thin.** They hold only the `@main` app, assets and entitlements, and import one root module (`AshBikeMobile`, `GotMindMobile`, `KoColorMobile`, `SeaweedMobile`).
- **Dependencies point downward:** Model → Data → Feature → root module. Feature modules never import each other; the root module composes them.
- **Model modules have no framework dependencies** beyond Foundation, so they stay fast to test.
- **UI modules default to `@MainActor` isolation** (`.defaultIsolation(MainActor.self)`).
- **Features depend on repositories (`RideRepository`, `ScoreRepository`, `VanityStore`, `BudgetStore`), not on SwiftData directly.** Repositories are injected with `.environment`.

## Building and testing

Open `ProBase.xcodeproj`, choose the **AshBike**, **GotMind**, **KoColor** or **Seaweed** scheme, and run.

From the command line:

```sh
# Build an app
xcodebuild -project ProBase.xcodeproj -scheme AshBike \
  -destination 'platform=iOS Simulator,name=iPhone 17' build

# Run a package's tests (Swift Testing)
cd Packages/AshBike && xcodebuild test -scheme AshBike-Package \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

Package test schemes are `AshBike-Package`, `Core-Package`, `GotMind`, `KoColor` and `Seaweed`. A package with more than one library product gets a `-Package` scheme.

## Adding a feature module

1. Add a `.target` to the app's `Packages/<App>/Package.swift`, depending only on Model, Data and Core.
2. Add it to the root module's dependencies (`AshBikeMobile` / `GotMindMobile` / `KoColorMobile` / `SeaweedMobile`) and wire it into navigation there.
3. Add a `.testTarget` for any logic.

No project-file changes are needed: app targets link only the root module.

## License

ProBase iOS is **source available, not open source**. The code is public so anyone can see exactly what the apps do. For example, you can check how AshBike handles your location and Apple Health data. The apps have no servers and no analytics, and your rides stay on your device and in Apple Health. The only outside service is Apple Maps, which loads map tiles from Apple. Seaweed never connects to banks or the internet: it only knows the amounts you type in or scan, and they stay on your device. Receipts are read on the iPhone with Vision and the on-device Apple Intelligence model, never sent to a server, and the photos aren't kept. KoColor keeps your collection and photos only on your device and reads colors from photos on the iPhone.

Personal and educational use is permitted. Commercial use and redistribution require prior written consent. See [LICENSE.md](LICENSE.md) for the full terms.
