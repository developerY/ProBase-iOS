# PhotoDo: App Store listing (v1.0)

Copy these into App Store Connect. The character counts were checked against Apple's limits.

| Field | Limit | Used |
|---|---|---|
| Name | 30 | 28 |
| Subtitle | 30 | 29 |
| Promotional text | 170 | 156 |
| Keywords | 100 bytes | 95 |
| Description | 4,000 | 1,600 |

The marketing, support and privacy pages are hosted on GitHub for now and will move to AshWave.com later. When they move, update all three URLs in App Store Connect and the Privacy Policy link in PhotoDo's Settings.

## Name: needs your decision

"Photodo" is already taken on the App Store, so the listing can't be just "PhotoDo". The proposal below adds the app's own tagline from its Home screen. App Store Connect checks availability when you enter it. Fallbacks: `PhotoDo: Photo Checklists` or `PhotoDo Projects`.

The name on the Home Screen stays **PhotoDo** (`CFBundleDisplayName`), whatever the store name is.

---

## Name

```
PhotoDo: Snap It, Then Do It
```

## Subtitle

```
Photo checklists for projects
```

## Promotional text

You can change this at any time without a new build.

```
Photograph the problem, check off the steps, see the result. Smart Advice suggests tips and missing tasks, privately on your device with Apple Intelligence.
```

## Keywords

App Store search already indexes the words in the name and subtitle, so they aren't repeated here.

```
todo,checklist,to-do,tasks,planner,home,repair,diy,renovation,budget,organizer,garden,ai,advice
```

## Description

```
Snap it, then do it.

PhotoDo turns anything you need to get done into a project with a checklist, photos and a budget. Fix the faucet, plant the garden, plan the trip: photograph the problem, check off the steps, and see the result.

CHECKLISTS THAT GET DONE
• Add tasks as fast as you can type, and check them off with a tap
• Finished tasks move to the bottom, so what's left is always on top
• Progress bars show how far along each project is
• Mark projects urgent or favorite, and archive them when they're done

PHOTOS FOR EVERY PROJECT
• Take photos with the camera or pick ones you already have
• Photograph the problem, the progress and the result
• Add captions, and see every photo full screen

SMART ADVICE, ON YOUR DEVICE
• Tap Smart Advice and Apple Intelligence reads your project
• Get tips, things to watch out for and advice on spending
• See tasks you might have missed, and add them with one tap
• It runs entirely on your device. Your project is never uploaded

BUDGETS THAT ADD UP
• Give a project a budget and log what you spend
• See what's left at a glance, before you go over

ORGANIZED YOUR WAY
• Group projects into categories with their own colors and symbols
• Start fast with templates like Grocery Run, Quick Fix and Moving Day
• Search across every project and task

PRIVATE BY DESIGN
• No account and no sign-in
• No ads, no analytics and no tracking
• Projects and photos stay on your device
• Photos you take aren't added to your photo library

Smart Advice needs a device that supports Apple Intelligence. Everything else works on any iPhone or iPad with iOS 26.
```

## Other fields

| Field | Value |
|---|---|
| Primary category | Productivity |
| Secondary category | Lifestyle (optional) |
| Age rating | 4+ (answer "None" to every content question) |
| Price | Your call |
| Privacy policy URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/photodo/PrivacyPolicy.md |
| Support URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/photodo/Support.md |
| Marketing URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/photodo/README.md |
| Copyright | 2026 ZoeWave |

## App Privacy answers (App Store Connect › App Privacy)

* **Do you or your third-party partners collect data from this app?** No.
* The listing will then show **Data Not Collected**. This matches `PhotoDo/PrivacyInfo.xcprivacy` and the privacy policy. Smart Advice runs on the on-device model, so no project data leaves the device.

## Age rating note

App Store Connect asks whether the app has AI-generated content. Smart Advice generates text with Apple's on-device model. Answer according to the current questionnaire, and mention that the output is short project advice limited by Apple's built-in safety guardrails.

## App Review notes

```
PhotoDo needs no account or sign-in, and it works fully offline.

To try it: on Home, tap a template such as "Quick Fix", then Save. In the project, check off tasks, tap Camera or Library to add a photo, and Add Expense to track the budget.

Smart Advice: in any project, tap "Smart Advice". It uses Apple's on-device Foundation Models framework (SystemLanguageModel) to suggest tips, risks and missing tasks, which can be added to the checklist. It needs a device with Apple Intelligence; on other devices the row is hidden. The project's text is processed only on the device; photos are not used and nothing is sent to any server.
```

## Screenshots

Not taken yet: they need real project photos. See "Retaking screenshots" below.

| Folder | Device | Size |
|---|---|---|
| `screenshots/iphone/` | 6.9-inch iPhone | 1320 × 2868 |
| `screenshots/ipad/` | 13-inch iPad | 2064 × 2752 |

Planned order:

1. `01-home.png`: urgent and favorite projects with photos
2. `02-project.png`: a project with its checklist, photos and budget
3. `03-advice.png`: Smart Advice for that project
4. `04-projects.png`: projects by category
5. `05-home-dark.png`: Home in dark mode

### Retaking screenshots

Run a Debug build with these environment variables (in the scheme, or with `SIMCTL_CHILD_` and `xcrun simctl launch`):

| Variable | Value |
|---|---|
| `PhotoDoSampleData` | `1`: sample projects in memory. Saved projects aren't touched |
| `PhotoDoSamplePhotos` | A folder on the Mac with photos named `garden-*`, `fence-*`, `trip-*` or `faucet-*`, attached to the matching sample project |
| `PhotoDoTab` | `0` Home, `1` Projects, `2` Settings |

None of this works in Release builds. Use your own photos: the simulator's sample photos belong to Apple and shouldn't appear in the listing.
