# ProBase iOS

Native iOS apps built with Swift, SwiftUI, SwiftData and Swift concurrency. Each app is designed for Apple platforms first; there is no shared code with other platforms.

| App | Bundle ID | Status |
|---|---|---|
| AshBike | `com.zoewave.probase.ashbike` | GPS ride tracking with Apple Health workouts and a Live Activity, live map and speed gauge, ride history with route map and charts, settings |
| GotMind | `com.zoewave.probase.gotmind` | Brain games: MemBlox (match falling emoji tiles from memory, with combos, stages, power-ups and ranks) and MindWave (repeat tone sequences and real melodies on a 4×4 grid, with the notes shown on a treble staff), a Hall of Fame; Zen (paced breathing, guided meditations with optional spoken guidance, mixable soundscapes generated on the device with a sleep timer, a Quiet Time meditation timer, mindfulness exercises and a pressure-free progress view); settings; and Learn to come |
| GoSwift | `com.zoewave.probase.goswift` | Caffeine and water: one-tap logging, caffeine on board from a half-life estimate, a sleep-ready time, a daily limit, a water goal, a 7-day history, and optional saving to Apple Health |
| Journal | `com.zoewave.probase.journal` | Private journal: entries with mood and photos, a month timeline, a daily writing prompt, On This Day, photo grid, search, and a Face ID lock that also hides entries in the app switcher |
| KoColor | `com.zoewave.probase.kocolor` | Beauty and wardrobe: expiry from the open-jar date with a Use First list, cost per use, labels read from photos with on-device Apple Intelligence, the signed KoColor catalog to browse and add from, and matching what you own to any color |
| PhotoDo | `com.zoewave.probase.photodo` | Photo-first projects: checklists, photos from the camera or library, budgets with expenses, categories and templates |
| SeaCatz | `com.zoewave.probase.seacatz` | Ocean conditions for water sports: a deterministic match for wing foiling, kiting, windsurfing, surfing, paddleboarding and sailing with every reason shown, wind/wave/tide/current cards, 24-hour to 7-day forecasts with charts, a spot map with search, and official weather alerts from Apple WeatherKit, and an honest safety screen (never "all clear") |
| SeaWeed | `com.zoewave.probase.seaweed` | Honest budgeting: bills come off income first, so Home shows the money you can really spend, with spending pace, chart, needs and wants, receipt scanning with on-device Apple Intelligence, bills and settings |

Requirements: Xcode 27, iOS 26 or later.

## Layout

```
ProBase.xcodeproj     Xcode project (app targets only)
AshBike/              AshBike app target: @main entry point and assets
GotMind/              GotMind app target: @main entry point and assets
GoSwift/              GoSwift app target: @main entry point, assets and HealthKit entitlement
Journal/              Journal app target: @main entry point and assets
KoColor/              KoColor app target: @main entry point, assets and privacy manifest
PhotoDo/              PhotoDo app target: @main entry point and assets
SeaCatz/              SeaCatz app target: @main entry point and assets
Seaweed/              Seaweed app target: @main entry point and assets
Packages/
├── Core/             CoreUtil (formatting, units), CoreUI (shared SwiftUI components)
├── AshBike/          AshBikeModel → AshBikeData, AshBikeTracking, AshBikeUI → Home / Rides / Settings → AshBikeMobile
├── GotMind/          GotMindModel → GotMindData → Games / Learn / Calm / Settings → GotMindMobile
├── GoSwift/          GoSwiftModel → GoSwiftData, GoSwiftUI → Today / History / Settings → GoSwiftMobile
├── Journal/          JournalModel → JournalData → Entries / Settings → JournalMobile
├── KoColor/          KoColorModel → KoColorData, KoColorUI → Vanity / Discover / Match / Settings → KoColorMobile
├── PhotoDo/          PhotoDoModel → PhotoDoData, PhotoDoUI → Projects / Settings → PhotoDoMobile
├── SeaCatz/          SeaCatzModel → SeaCatzData, SeaCatzUI → Conditions / Forecast / Spots / Safety / Settings → SeaCatzMobile
└── Seaweed/          SeaweedModel → SeaweedData, SeaweedUI, SeaweedScan → Home / Spending / Bills / Settings → SeaweedMobile
```

### Rules

- **App targets stay thin.** They hold only the `@main` app, assets and entitlements, and import one root module (`AshBikeMobile`, `GotMindMobile`, `GoSwiftMobile`, `JournalMobile`, `KoColorMobile`, `PhotoDoMobile`, `SeaCatzMobile`, `SeaweedMobile`).
- **Dependencies point downward:** Model → Data → Feature → root module. Feature modules never import each other; the root module composes them.
- **Model modules have no framework dependencies** beyond Foundation, so they stay fast to test.
- **UI modules default to `@MainActor` isolation** (`.defaultIsolation(MainActor.self)`).
- **Features depend on repositories (`RideRepository`, `ScoreRepository`, `FuelStore`, `JournalStore`, `VanityStore`, `PhotoDoStore`, `BudgetStore`, `SpotStore`), not on SwiftData or the network directly.** Repositories are injected with `.environment`.

## Building and testing

Open `ProBase.xcodeproj`, choose the **AshBike**, **GotMind**, **GoSwift**, **Journal**, **KoColor**, **PhotoDo**, **SeaCatz** or **Seaweed** scheme, and run.

From the command line:

```sh
# Build an app
xcodebuild -project ProBase.xcodeproj -scheme AshBike \
  -destination 'platform=iOS Simulator,name=iPhone 17' build

# Run a package's tests (Swift Testing)
cd Packages/AshBike && xcodebuild test -scheme AshBike-Package \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

Package test schemes are `AshBike-Package`, `Core-Package`, `GotMind`, `GoSwift`, `Journal`, `KoColor`, `PhotoDo`, `SeaCatz` and `Seaweed`. A package with more than one library product gets a `-Package` scheme.

## Adding a feature module

1. Add a `.target` to the app's `Packages/<App>/Package.swift`, depending only on Model, Data and Core.
2. Add it to the root module's dependencies (`AshBikeMobile` / `GotMindMobile` / `GoSwiftMobile` / `JournalMobile` / `KoColorMobile` / `PhotoDoMobile` / `SeaCatzMobile` / `SeaweedMobile`) and wire it into navigation there.
3. Add a `.testTarget` for any logic.

No project-file changes are needed: app targets link only the root module.

## License

ProBase iOS is **source available, not open source**. The code is public so anyone can see exactly what the apps do. For example, you can check how AshBike handles your location and Apple Health data. The apps have no servers and no analytics, and your rides stay on your device and in Apple Health. AshBike's only outside service is Apple Maps, which loads map tiles from Apple. Seaweed never connects to banks or the internet: it only knows the amounts you type in or scan, and they stay on your device. Receipts are read on the iPhone with Vision and the on-device Apple Intelligence model, never sent to a server, and the photos aren't kept. GotMind keeps game scores and Zen history on your device, and its sounds and spoken guidance are generated on the iPhone. PhotoDo keeps projects and photos only on your device; photos you take or pick are resized on the iPhone and never uploaded. KoColor keeps your collection and photos only on your device and reads colors from photos on the iPhone. Journal keeps entries and photos only on your device and can lock them with Face ID. GoSwift keeps your drink log only on your device; saving to Apple Health is off unless you turn it on, it only writes water and caffeine, and it never reads your health data. SeaCatz is the only app that fetches data from the internet: it sends a spot's coordinates, and nothing else, to the Open-Meteo forecast service and to Apple WeatherKit for official alerts, and uses Apple Maps for the map and place search. Its spots and settings stay on your device, and it uses your location only when you tap the location button.

Personal and educational use is permitted. Commercial use and redistribution require prior written consent. See [LICENSE.md](LICENSE.md) for the full terms.
