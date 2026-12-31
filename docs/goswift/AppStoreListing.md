# GoSwift: App Store listing (v1.0)

Copy these into App Store Connect. The character counts were checked against Apple's limits.

| Field | Limit | Used |
|---|---|---|
| Name | 30 | 25 |
| Subtitle | 30 | 29 |
| Promotional text | 170 | 139 |
| Keywords | 100 bytes | 100 |
| Description | 4,000 | 1,655 |

The marketing, support and privacy pages are hosted on GitHub for now and will move to AshWave.com later. When they move, update all three URLs in App Store Connect and the Privacy Policy link in GoSwift's Settings.

## About the name

**"GoSwift" on its own is already taken on the App Store**, and there's no App Store Connect record for this app yet. Create one with bundle ID `com.zoewave.probase.goswift` and one of these names:

1. **GoSwift: Caffeine & Water** (suggested; Google Play uses "GoSwift Fuel Tracker")
2. **GoSwift Fuel Tracker**
3. **GotSwift**, if you'd like it to match GotMind. The app's Home Screen name would need to change too.

The Home Screen name (`CFBundleDisplayName`) stays **GoSwift** unless you pick option 3.

---

## Name

```
GoSwift: Caffeine & Water
```

## Subtitle

```
Caffeine tracker & sleep time
```

## Promotional text

You can change this at any time without a new build.

```
Log coffee and water in a tap. See how much caffeine is still on board and when you'll be ready for sleep. No account, no ads, no tracking.
```

## Keywords

App Store search already indexes the words in the name and subtitle, so they aren't repeated here.

```
coffee,tea,espresso,energy,hydration,drink,intake,log,sleep,half-life,mg,limit,health,wellness,habit
```

## Description

```
Caffeine and water, at a glance.

GoSwift helps you pace your caffeine, drink enough water, and protect your sleep. Log a drink in a tap, and GoSwift estimates how much caffeine is still in your body, now and for the rest of the day.

CAFFEINE ON BOARD
• See roughly how much caffeine is still in your body right now
• A chart of the last and next 12 hours, with your sleep threshold
• Sleep-Ready: when caffeine should drop low enough for sleep
• Today's total against your daily limit

LOG IN A TAP
• Floating Water and Caffeine buttons on every screen
• Common drinks with typical amounts, from espresso to cold brew, tea and energy drinks
• If You Have It: see your day's total and sleep-ready time before you log
• Log drinks from earlier by changing the time

YOUR WEEK
• The last 7 days of caffeine and water, with your limit and goal
• Your Week: days over your limit, days you met your water goal, and your usual last caffeine

MADE FOR YOU
• Set your daily limit, caffeine half-life and sleep threshold
• Find a Limit for You: a reference limit from your weight, which isn't saved
• Water in milliliters or ounces, with a daily goal

PRIVATE BY DESIGN
• No account and no sign-in
• No ads, no analytics and no tracking
• Your log stays on your device
• Optional: save drinks to Apple Health. GoSwift never reads your health data
• Export your log as a CSV file at any time

GoSwift is a general wellness app. Its caffeine estimates use a simple half-life model, and people differ a lot. It isn't medical advice. If you're pregnant, take medicine or have a heart condition, ask your doctor about caffeine.

Questions? Email Developer@ZoeWave.com.
```

## Category

* **Primary:** Health & Fitness
* **Secondary:** Food & Drink

## URLs

| Field | URL |
|---|---|
| Support URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/goswift/Support.md |
| Marketing URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/goswift/README.md |
| Privacy Policy URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/goswift/PrivacyPolicy.md |

## App Privacy

Answer **"No, we do not collect data from this app."** The result is **Data Not Collected**.

GoSwift has no networking, analytics, ads or third-party SDKs. The log stays in the app's on-device SwiftData store. Saving to Apple Health writes to the Health store on the device, under the person's control, so ZoeWave doesn't collect it. `GoSwift/PrivacyInfo.xcprivacy` declares no tracking and no collected data, and lists UserDefaults (reason CA92.1) for settings.

## Age rating

Answer **None** to every content question, including Medical or Treatment Information (GoSwift gives general wellness estimates, not medical information), and **No** to unrestricted web access, user-generated content and messaging. This gives **4+**.

## HealthKit

* The HealthKit capability is on (`GoSwift.entitlements`), with no clinical health records and no background delivery.
* GoSwift requests **write only** for Dietary Water and Dietary Caffeine, and only after the person turns on Settings › Save to Apple Health. It requests no read types.
* The privacy policy link is in Settings › Privacy, as App Review requires for HealthKit apps.

## Export compliance

`ITSAppUsesNonExemptEncryption` is `NO` in the build, so App Store Connect won't ask about encryption.

## App Review notes

```
GoSwift has no account, sign-in or network features. Everything works offline, and the log stays on the device.

On first launch, a wellness notice explains that caffeine estimates come from a simple half-life model and aren't medical advice. Tap Get Started.

To try it: tap Caffeine, choose a drink, and tap Log. Today shows the estimated caffeine on board, a chart and the Sleep-Ready time. History shows the last 7 days and a weekly summary.

HealthKit: optional and off by default. Settings > Save to Apple Health asks for write access to Dietary Water and Dietary Caffeine, and then saves each logged drink to Health (and deletes it there when it's deleted in GoSwift). GoSwift never reads Health data and never uses it for advertising.

Settings > Find a Limit for You shows an informational reference limit from weight (5.7 mg/kg for adults, at most 400 mg; 2.5 mg/kg for teens 16-17, at most 100 mg). The weight isn't saved.
```

## Screenshots

Taken on iOS 27.3 simulators with sample data. The status bar shows the real time, so it matches the chart's "Now" line.

| Folder | Device | Size |
|---|---|---|
| `screenshots/iphone/` | 6.9-inch iPhone | 1320 × 2868 |
| `screenshots/ipad/` | 13-inch iPad | 2064 × 2752 |

Order:

1. `01-today.png`: caffeine on board, the 24-hour chart, sleep-ready time and water
2. `02-history.png`: the last 7 days and Your Week
3. `03-log.png`: logging a latte, with If You Have It
4. `04-settings.png`: limits, water, Apple Health and privacy
5. `05-today-dark.png` (iPhone) and `05-history-dark.png` (iPad): dark mode

### Retaking screenshots

Run a Debug build with these environment variables (in the scheme, or with `SIMCTL_CHILD_` and `xcrun simctl launch`):

| Variable | Value |
|---|---|
| `GoSwiftSampleData` | `1`: a week of sample drinks in memory, and no first-launch notice. The saved log isn't touched |
| `GoSwiftTab` | `today`, `history` or `settings` |

None of this works in Release builds. Today's sample drinks run up to the current time, so take the screenshots in the afternoon. Don't override the status bar time: it should match the chart's "Now". On iPad, the simulator's time override shows the wrong weekday.
