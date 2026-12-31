# GotMind: App Store listing (v1.0)

Copy these into App Store Connect. The character counts were checked against Apple's limits.

| Field | Limit | Used |
|---|---|---|
| Name | 30 | 27 |
| Subtitle | 30 | 29 |
| Promotional text | 170 | 152 |
| Keywords | 100 bytes | 98 |
| Description | 4,000 | 1,569 |

The marketing, support and privacy pages are hosted on GitHub for now and will move to AshWave.com later. When they move, update all three URLs in App Store Connect and the Privacy Policy link in GotMind's Settings.

## About the name

The App Store Connect record is currently named **GotMind**. The suggested store name, **GotMind: Games, Learn & Zen**, matches Google Play and says what's inside. You can rename the record any time before you submit. The Home Screen name (`CFBundleDisplayName`) stays **GotMind**.

---

## Name

```
GotMind: Games, Learn & Zen
```

## Subtitle

```
Brain games, lessons and calm
```

## Promotional text

You can change this at any time without a new build.

```
A new lesson and word every day, memory games with a Hall of Fame, and breathing, meditation and soundscapes to unwind. No account, no ads, no tracking.
```

## Keywords

App Store search already indexes the words in the name and subtitle, so they aren't repeated here.

```
brain,memory,training,puzzle,meditation,breathing,mindfulness,relax,sleep,trivia,facts,focus,words
```

## Description

```
Train, learn and unwind.

GotMind brings together three ways to look after your mind: games to exercise it, lessons to feed your curiosity, and Zen to help you slow down.

GAMES: EXERCISE YOUR MIND
• MemBlox: remember the tiles before they flip, then match pairs as they fall
• MindWave: repeat growing sequences of tones and melodies
• Hall of Fame: your top scores for each game, with medals and grades

LEARN: SOMETHING NEW IN FIVE MINUTES
• Today's Lesson: a new lesson every day, on science, the brain, nature, history, language and more
• Key points and a Knowledge Check in every lesson
• Learning paths like Understanding the Universe and Understanding the Brain
• Word of the Day, with its pronunciation, meaning and origin
• My Learning: finished and saved lessons, and your daily streak
• Lessons are built in, so Learn works offline

ZEN: FIND YOUR CALM
• Breathing: relaxing, box, equal and custom patterns, with an animated guide
• Meditations: guided sessions for calm, focus and sleep, with optional voice guidance
• Soundscapes: ocean waves, rain, forest, stream and night ambience that keep playing when you lock your device
• Quiet Time: a meditation timer with bells
• Mindfulness: 5-4-3-2-1 grounding and a body scan
• Progress: your mindful minutes and recent sessions

PRIVATE BY DESIGN
• No account and no sign-in
• No ads, no analytics and no tracking
• Your scores, sessions and progress stay on your device
• No permissions needed

GotMind is for relaxation, learning and fun. It isn't medical advice.

Questions? Email Developer@ZoeWave.com.
```

## Category

* **Primary:** Education
* **Secondary:** Health & Fitness

## URLs

| Field | URL |
|---|---|
| Support URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/gotmind/Support.md |
| Marketing URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/gotmind/README.md |
| Privacy Policy URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/gotmind/PrivacyPolicy.md |

## App Privacy

Answer **"No, we do not collect data from this app."** The result is **Data Not Collected**.

GotMind has no networking, analytics, ads or third-party SDKs. Scores, Zen sessions and learning progress stay in the app's on-device SwiftData store. `GotMind/PrivacyInfo.xcprivacy` declares no tracking and no collected data, and lists UserDefaults (reason CA92.1) for settings.

## Age rating

Answer **None** to every content question, and **No** to unrestricted web access, user-generated content and messaging. This gives **4+**. The lessons are factual and suitable for all ages.

## Export compliance

`ITSAppUsesNonExemptEncryption` is `NO` in the build, so App Store Connect won't ask about encryption.

## App Review notes

```
GotMind has no account, sign-in or network features. Everything works offline, and all data stays on the device.

Games, Learn and Zen are on the front page. Learn's lessons are built into the app; open Learn, tap a lesson, answer its Knowledge Check and tap Finish Lesson.

Background audio (UIBackgroundModes: audio): Zen soundscapes, meditation voice guidance and Quiet Time bells keep playing when the device is locked. To try it: Zen > Soundscapes, play Ocean Waves, then lock the device. Leaving Zen stops the sound.

GotMind doesn't request any permissions.
```

## Screenshots

Taken on iOS 27.3 simulators with sample data.

| Folder | Device | Size |
|---|---|---|
| `screenshots/iphone/` | 6.9-inch iPhone | 1320 × 2868 |
| `screenshots/ipad/` | 13-inch iPad | 2064 × 2752 |

Order:

1. `01-home.png`: the front page with Games, Learn, Zen and Today
2. `02-learn.png`: Learn with today's lesson, Word of the Day, progress and paths
3. `03-lesson.png`: the "Galaxies: Islands of Stars" lesson
4. `04-game.png`: MemBlox in progress
5. `05-zen.png`: Zen with today's suggestion and activities
6. `06-home-dark.png` (iPhone) and `06-learn-dark.png` (iPad): dark mode

### Retaking screenshots

Run a Debug build with these environment variables (in the scheme, or with `SIMCTL_CHILD_` and `xcrun simctl launch`):

| Variable | Value |
|---|---|
| `GotMindSampleData` | `1`: sample scores, Zen sessions and learning progress in memory. Saved data isn't touched |
| `GotMindScreen` | `games`, `learn`, `zen` or `settings` to open that screen |

None of this works in Release builds. The lesson and game screenshots need taps: open a learning path's lesson, or start MemBlox and play a few moves.
