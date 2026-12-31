# AshBike: App Store listing (v1.0)

Copy these into App Store Connect. The character counts were checked against Apple's limits.

| Field | Limit | Used |
|---|---|---|
| Name | 30 | 26 |
| Subtitle | 30 | 30 |
| Promotional text | 170 | 162 |
| Keywords | 100 bytes | 99 |
| Description | 4,000 | 1,388 |

The marketing, support and privacy pages are hosted on GitHub for now and will move to AshWave.com later. When they move, update all three URLs in App Store Connect and the Privacy Policy link in AshBike's Settings.

If the name is taken, fall back to `AshBike: Cycling Tracker` or `AshBike Ride Tracker`.

## What's in version 1.0

iPhone and iPad only. Bluetooth sensors, the Apple Watch app and the AI features from the Android version are not in 1.0. Don't mention them in the listing until they ship.

---

## Name

```
AshBike: Bike Ride Tracker
```

## Subtitle

```
Speed, distance and your route
```

## Promotional text

You can change this at any time without a new build.

```
Tap Start Ride and go. AshBike shows your speed, distance and climb live, draws your route, and saves every ride to Apple Health. No account, no ads, no tracking.
```

## Keywords

App Store search already indexes the words in the name and subtitle, so they aren't repeated here.

```
cycling,bicycle,cycle,speedometer,gps,odometer,cyclist,map,health,workout,commute,mtb,road,calories
```

## Description

```
A simple, private bike computer for your iPhone and iPad.

Tap Start Ride and AshBike shows your speed on a big gauge, with time, distance, average speed and climb underneath and your route drawn on the map as you go.

LIVE AS YOU RIDE
• A big speed gauge you can read at a glance
• Time, distance, average speed and climb, always on screen
• Your route drawn on the map
• Keeps recording with the screen locked, with your ride on the Lock Screen and in the Dynamic Island

EVERY RIDE, BY MONTH
• Rides grouped by month with total distance and time
• A small map of each route in the list
• Open a ride for its full route, plus speed and elevation charts

WORKS WITH APPLE HEALTH
• Each ride is saved to Apple Health as a cycling workout, with its distance, route and energy burned, so it counts toward your Activity rings
• Wear an Apple Watch and your heart rate and energy appear with your rides
• No watch? AshBike estimates calories from your speed and your weight
• Health is optional. AshBike works without it

PRIVATE BY DESIGN
• No account and no sign-in
• No ads, no analytics and no tracking
• Rides stay on your device and in Apple Health
• Location is never used in the background unless you're recording a ride

THE DETAILS
• Kilometers or miles
• Light and dark mode
• Made for iPhone and iPad

Watch your surroundings, not your screen. Follow traffic laws and ride safely.
```

## Other fields

| Field | Value |
|---|---|
| Primary category | Health & Fitness |
| Secondary category | Navigation (optional) |
| Age rating | 4+ (answer "None" to every content question) |
| Price | Your call |
| Privacy policy URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/ashbike/PrivacyPolicy.md |
| Support URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/ashbike/Support.md |
| Marketing URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/ashbike/README.md |
| Copyright | 2026 ZoeWave |

## App Privacy answers (App Store Connect › App Privacy)

* **Do you or your third-party partners collect data from this app?** No.
* The listing will then show **Data Not Collected**. This matches `AshBike/PrivacyInfo.xcprivacy` and the privacy policy. Location and Health data stay on the device and in Apple Health, so they aren't "collected" in Apple's sense.

## App Review notes

```
AshBike needs no account or sign-in, and it works offline apart from Apple Maps tiles.

To try it: on the Ride tab, tap Start Ride and allow location. Speed, distance and the route update as the device moves (in the Simulator, use Features > Location > City Bicycle Ride). Tap Stop Ride, then Save Ride, and the ride appears on the Rides tab. Tap a ride to see its route and charts.

Apple Health is optional. If allowed, each saved ride is written to Health as a cycling workout with distance, route and active energy. AshBike reads active energy and heart rate to show them with rides, and reads weight and height only when the user taps Import from Apple Health in Settings > Rider Profile, to estimate calories. Health data is never sent off the device or used for advertising.

Location is "While Using the App" only. It shows the user on the map while the app is open. The location background mode keeps a ride recording while the screen is locked, and is used only while a ride is in progress.
```

## Screenshots

Upload in this order. Sizes are Apple's required largest sizes, so App Store Connect scales them for smaller devices.

| Folder | Device | Size |
|---|---|---|
| `screenshots/iphone/` | 6.9-inch iPhone | 1320 × 2868 |
| `screenshots/ipad/` | 13-inch iPad | 2064 × 2752 |

1. `01-ride.png`: the Ride screen with the speed gauge and map (on iPhone, a ride in progress)
2. `02-rides.png`: rides by month with route maps
3. `03-settings.png`: Settings and the privacy promises
4. `04-rides-dark.png`: Rides in dark mode

The rides are sample data. To retake the list and Settings shots, run a Debug build with the environment variables `AshBikeSampleData=1` and `AshBikeTab=0` to `2` (Ride, Rides, Settings). From the command line:

```
SIMCTL_CHILD_AshBikeSampleData=1 SIMCTL_CHILD_AshBikeTab=1 xcrun simctl launch <device> com.zoewave.probase.ashbike
```

The launch arguments `-AshBikeSampleData -AshBikeTab 1` do the same from an Xcode scheme. The sample rides live in memory only and never touch saved rides, and none of this works in Release builds.

For the live ride shot, start a ride, then run `xcrun simctl location <device> start --speed=7 --interval=1 <waypoints>` so the route moves. Start the route after the ride, or it may stall at "Waiting for GPS".
