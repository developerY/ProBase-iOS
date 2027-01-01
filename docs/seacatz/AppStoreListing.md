# SeaCatz: App Store listing (v1.0)

Copy these into App Store Connect. The character counts were checked against Apple's limits.

| Field | Limit | Used |
|---|---|---|
| Name | 30 | 7 |
| Subtitle | 30 | 28 |
| Promotional text | 170 | 150 |
| Keywords | 100 bytes | 99 |
| Description | 4,000 | 2,002 |

The marketing, support and privacy pages are hosted on GitHub for now. When they move, update all three URLs in App Store Connect and the Privacy Policy and Support links in SeaCatz's Settings.

There's no App Store Connect record yet. Create one named **SeaCatz** with bundle ID `com.zoewave.probase.seacatz`. The Home Screen name (`CFBundleDisplayName`) is also SeaCatz. If App Store Connect says the name is taken, use `SeaCatz: Wind, Waves & Tide` (27 characters) instead; the keywords still work with it.

## Before you submit: enable WeatherKit

Official alerts need WeatherKit turned on for the app ID. In the developer portal, open Identifiers › `com.zoewave.probase.seacatz` and enable **WeatherKit** under both Capabilities and App Services, then save. Until then, alert checks fail with "WeatherKit could not generate an authentication token" and SeaCatz shows "Official Alerts Unavailable". The build already has the `com.apple.developer.weatherkit` entitlement.

WeatherKit's included monthly calls come with the Apple Developer Program membership. Check the current allowance in the portal's WeatherKit section.

## Before you submit: Open-Meteo terms

SeaCatz gets its forecasts from Open-Meteo's free API. **Open-Meteo's free API is for non-commercial use.** A free app with no ads may qualify, but ZoeWave is a company and plans to sell the app portfolio. Read https://open-meteo.com/en/terms and either confirm the free tier applies, or subscribe to an Open-Meteo API plan (the app would then need the API key and the `customer-` API hosts). The data license (CC BY 4.0) also requires the attribution SeaCatz already shows on the Conditions and Forecast screens and in Settings.

---

## Name

```
SeaCatz
```

## Subtitle

```
Surf, kite & wing conditions
```

## Promotional text

You can change this at any time without a new build.

```
Wind, waves, tide and current, matched to your sport, with every reason shown. Plan the best window for your session. No account, no ads, no tracking.
```

## Keywords

App Store search already indexes the words in the name and subtitle, so they aren't repeated here. Wind, wave and tide are included because the name no longer says them.

```
kitesurf,windsurf,foil,sup,paddleboard,sailing,swell,forecast,beach,ocean,marine,sea,wind,wave,tide
```

## Description

```
Know your water before you go.

SeaCatz helps wing foilers, kiters, windsurfers, surfers, paddleboarders and sailors decide when and where to go. Pick your sport and spot, and SeaCatz matches the forecast to clear rules for that sport, then shows you exactly why.

A MATCH FOR YOUR SPORT
• Good Match, Mixed or Poor Match for wing foiling, kitesurfing, windsurfing, surfing, paddleboarding and sailing
• Why? See what helps, what holds it back, and how wind, waves, tide, current, weather and water each counted
• The exact rules behind every match, so the same readings always give the same answer
• The best window in the next 24 hours, and whether conditions are improving or getting worse

EVERY READING, EXPLAINED
• Wind and gusts, waves, swell, tide, current, water temperature, weather and UV
• Tap any reading to see what it means and where it came from
• Knots, m/s, km/h or mph; meters or feet; °C or °F
• Times in the spot's local time

PLAN AHEAD
• 24-hour, 3-day and 7-day forecasts
• An hour-by-hour match strip for your sport
• Wind chart with your sport's preferred range, plus wave and tide charts

YOUR SPOTS
• Popular spots around the world to start with
• Search for a beach, tap the map, or use your location

HONEST ABOUT SAFETY
• Official weather alerts from Apple Weather, and an alert in effect lowers the match
• Never "all clear": alerts don't cover every hazard, and SeaCatz says so
• A safety checklist for your sport, and what to do in an emergency

PRIVATE BY DESIGN
• No account, no ads, no analytics and no tracking
• Your spots stay on your device
• Only a spot's coordinates are sent, to Open-Meteo and Apple WeatherKit
• Location is optional, used only when you tap the location button

SeaCatz is a planning aid, not a safety service. Forecasts can be wrong. Always check official warnings and local conditions, and know your limits.

Weather and marine data by Open-Meteo.com, CC BY 4.0. Official alerts from Apple Weather.

Questions? Email Developer@ZoeWave.com.
```

## Category

* **Primary:** Weather
* **Secondary:** Sports

## URLs

| Field | URL |
|---|---|
| Support URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/seacatz/Support.md |
| Marketing URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/seacatz/README.md |
| Privacy Policy URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/seacatz/PrivacyPolicy.md |

## App Privacy

Answer **"No, we do not collect data from this app."** The result is **Data Not Collected**.

Why this is accurate:
* SeaCatz has no servers, analytics, ads or third-party SDKs. Spots and settings stay on the device.
* The only network requests go to Open-Meteo (a spot's coordinates, to return a forecast), to Apple WeatherKit (a spot's coordinates, to return official alerts) and to Apple Maps (search, place names and map tiles). Apple counts data as "collected" only when it's kept longer than needed to serve the request in real time. SeaCatz sends no identifiers, and ZoeWave receives nothing.
* Location is used on the device, only when the person taps the location button. It's never sent to ZoeWave.

If Open-Meteo is replaced by a service that logs requests for other uses, revisit this answer (Location › Coarse Location, not linked to the user).

`SeaCatz/PrivacyInfo.xcprivacy` declares no tracking and no collected data, and lists UserDefaults (reason CA92.1) for settings.

## Age rating

Answer **None** to every content question, and **No** to unrestricted web access, user-generated content and messaging. This gives **4+**.

## Export compliance

`ITSAppUsesNonExemptEncryption` is `NO` in the build (it only uses HTTPS through the system), so App Store Connect won't ask about encryption.

## App Review notes

```
SeaCatz has no account or sign-in. It needs an internet connection for forecasts, which come from the Open-Meteo API (open-meteo.com). Official weather alerts come from WeatherKit.

On first launch, a notice explains that SeaCatz is a planning aid, not a safety service. Tap I Understand.

To try it: Conditions shows the match for the selected sport at Tarifa. Tap another sport chip to change it, and tap the match card to see the reasons. Forecast shows the 24-hour, 3-day and 7-day outlook. Spots lets you search for a place (for example "Biarritz"), tap the map, or tap the location button to add a spot.

Location is optional and "While Using the App" only. It's requested only when the location button on the Spots map is tapped, to add a spot there.

SeaCatz never shows "all clear" or "safe". The Conditions and Safety screens show official alerts from WeatherKit where available, with the Apple Weather mark and a link to each alert; when none are reported, they say alerts don't cover every hazard.
```

## Screenshots

Taken on iOS 27.3 simulators with sample data. The status bar shows the real time, so it matches the forecast charts.

| Folder | Device | Size |
|---|---|---|
| `screenshots/iphone/` | 6.9-inch iPhone | 1320 × 2868 |
| `screenshots/ipad/` | 13-inch iPad | 2064 × 2752 |

Order:

1. `01-conditions.png`: the wing foiling match at Tarifa, the official alerts card and condition cards
2. `02-forecast.png`: the match strip and wind, wave and tide charts
3. `03-spots.png`: the map with the Liquid Glass spot card
4. `04-safety.png`: official alerts and the checklist
5. `05-conditions-dark.png` (iPhone) and `05-forecast-dark.png` (iPad): dark mode

### Retaking screenshots

Run a Debug build with these environment variables (in the scheme, or with `SIMCTL_CHILD_` and `xcrun simctl launch`):

| Variable | Value |
|---|---|
| `SeaCatzSampleData` | `1`: built-in sample conditions for every spot, the starting spots, and no first-launch notice. Saved spots aren't touched and no network requests are made for forecasts |
| `SeaCatzTab` | `conditions`, `forecast`, `spots`, `safety` or `settings` |
| `SeaCatzSampleAlert` | `1`: adds a sample Small Craft Advisory to every spot (with `SeaCatzSampleData`) |

None of this works in Release builds. The sample wind builds through the afternoon, so take screenshots in the afternoon for a good match at Tarifa.
