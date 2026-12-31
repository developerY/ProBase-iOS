# SeaWeed: App Store listing (v1.0)

Copy these into App Store Connect. The character counts were checked against Apple's limits.

| Field | Limit | Used |
|---|---|---|
| Name | 30 | 28 |
| Subtitle | 30 | 29 |
| Promotional text | 170 | 160 |
| Keywords | 100 bytes | 94 |
| Description | 4,000 | 1,691 |

The marketing, support and privacy pages are hosted on GitHub for now and will move to AshWave.com later. When they move, update all three URLs in App Store Connect and the Privacy Policy link in SeaWeed's Settings.

If the name is taken, fall back to `SeaWeed Budget` or `SeaWeed: Budget & Bills`.

## Brand

* **Name:** SeaWeed, with a capital W. It sounds like "see weed": seeing through the weeds.
* **Brand promise:** See through the weeds in your finances.
* **Keep the money purpose unmistakable** in every image and line of copy, so the name is never read as a cannabis reference.
* Code identifiers (`SeaweedRootView`, the `Seaweed` package and scheme) and the bundle ID `com.zoewave.probase.seaweed` stay as they are.

---

## Name

```
SeaWeed: Money Left to Spend
```

## Subtitle

```
Bills first, then what's left
```

## Promotional text

You can change this at any time without a new build.

```
See through the weeds. SeaWeed takes your bills off your income first, then shows the money you really have left this month, and about how much that is per day.
```

## Keywords

App Store search already indexes the words in the name and subtitle, so they aren't repeated here.

```
budget,budgeting,expense,tracker,receipt,scanner,income,savings,finance,planner,paycheck,wants
```

## Description

```
See through the weeds in your finances.

Most budget apps show what you've already spent. SeaWeed shows what you can still spend.

Tell SeaWeed your monthly take-home pay and your bills. It takes the bills off first, so the number on the Home screen is money you can really use this month, and it shows roughly how much that leaves you per day.

LEFT TO SPEND, AT A GLANCE
• See the money left for the month and about how much a day that gives you
• "How it adds up" shows income, bills, spending and what's left, so the number is never a mystery
• A chart compares your spending so far with an even pace for the month, so you know early if you're running ahead
• Needs and wants are split out, so you can see how much was essential

SCAN A RECEIPT, SKIP THE TYPING
• Point the camera at a receipt, or pick a photo you already have
• SeaWeed finds the store, total, date, category and items for you
• On devices with Apple Intelligence, receipts are read by Apple's on-device model. On others, SeaWeed's own rules do the job
• You check everything before it's saved, and the receipt photo isn't kept

BILLS, ANY SCHEDULE
• Add rent, phone, subscriptions and anything else that repeats
• Weekly, every two weeks, monthly, quarterly or yearly. SeaWeed works out the monthly cost for you

PRIVATE BY DESIGN
• No account, no sign-in and no bank login
• No ads, no analytics and no tracking
• Everything stays on your device. Receipts are read on your device and never uploaded
• Delete the app and your data goes with it

THE DETAILS
• Works in any currency
• Light and dark mode

SeaWeed is a budgeting tool, not a bank or a financial advisor. It doesn't connect to your accounts or move money.
```

## Other fields

| Field | Value |
|---|---|
| Primary category | Finance |
| Secondary category | Productivity (optional) |
| Age rating | 4+ (answer "None" to every content question) |
| Price | Your call |
| Privacy policy URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/seaweed/PrivacyPolicy.md |
| Support URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/seaweed/Support.md |
| Marketing URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/seaweed/README.md |
| Copyright | 2026 ZoeWave |

## App Privacy answers (App Store Connect › App Privacy)

* **Do you or your third-party partners collect data from this app?** No.
* The listing will then show **Data Not Collected**. This matches `Seaweed/PrivacyInfo.xcprivacy` and the privacy policy.

## App Review notes

```
SeaWeed needs no account or sign-in, and it works fully offline.

To try it: tap "Set Monthly Income" on Home, add a bill on the Bills tab, then tap Add Expense or the camera button to scan any printed receipt. Receipt reading runs entirely on the device: with Apple Intelligence where it's available, and SeaWeed's built-in rules otherwise.
```

## Screenshots

Upload in this order. Sizes are Apple's required largest sizes, so App Store Connect scales them for smaller devices.

| Folder | Device | Size |
|---|---|---|
| `screenshots/iphone/` | 6.9-inch iPhone | 1320 × 2868 |
| `screenshots/ipad/` | 13-inch iPad | 2064 × 2752 |

1. `01-home.png`: left to spend, pace and the month chart
2. `02-spending.png`: expenses by day, needs and wants
3. `03-bills.png`: bills taken off first
4. `04-home-dark.png`: Home in dark mode

The data is sample data, shown as December 16 so the month is half gone. To retake them, run a Debug build with the launch arguments `-SeaweedSampleData -SeaweedDate 2026-12-16 -SeaweedTab 0` (tabs 0 to 3). The sample data lives in memory only and never touches a real budget, and these arguments do nothing in Release builds.
