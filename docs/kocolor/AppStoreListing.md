# KoColor: App Store listing (v1.0)

Copy these into App Store Connect. The character counts were checked against Apple's limits.

| Field | Limit | Used |
|---|---|---|
| Name | 30 | 7 |
| Subtitle | 30 | 30 |
| Promotional text | 170 | 163 |
| Keywords | 100 bytes | 98 |
| Description | 4,000 | 2,239 |

The marketing, support and privacy pages are hosted on GitHub for now. When they move, update all three URLs in App Store Connect and the Privacy Policy and Support links in KoColor's Settings.

Create the App Store Connect record named **KoColor** with bundle ID `com.zoewave.probase.kocolor` (Apps › + › New App, platform iOS, primary language English (U.S.), SKU `kocolor-ios`). The Home Screen name (`CFBundleDisplayName`) is also KoColor. If App Store Connect says the name is taken, use `KoColor: Makeup & Color` (23 characters) instead; the keywords still work with it.

## Before you submit

1. **Publish the production catalog.** The live catalog at cdn.kocolor.com is signed with the development key ID `atelier-dev-01`, and every product photo has its SKU and name printed across it (for example "kc-conditioner-901"). Reviewers and customers will see these in Discover. Publish the final catalog and photos, then retake `02-discover.png` on iPhone and iPad (see *Retaking screenshots*). The app already accepts catalogs signed by KoColor's root key under the IDs `atelier-prod-01`, `fashion-prod-01` and `cosmetics-prod-01`, so no new build is needed for that.
2. **Check the catalog server's logs.** The App Privacy answer below ("Data Not Collected") is right only if cdn.kocolor.com and kocolor-cdn.pages.dev don't keep request logs (IP addresses) beyond what's needed to serve the files, and have no analytics turned on (for example Cloudflare Web Analytics). If they do, change the answer as described under *App Privacy*.
3. **Confirm the catalog's content rights.** App Store Connect asks whether the app shows third-party content. Answer **No** only if ZoeWave (or KoColor) owns or has licensed all catalog photos, product names and brand names. If the catalog includes other brands' products, answer **Yes** and confirm you have the rights.
4. **Try label reading on a real iPhone.** The Simulator can't run the subject cut-out that picks a product's color (it falls back to the most common color in the photo). On a device with Apple Intelligence, add a new item from a photo of a lipstick or serum box and check the name, brand, type, shade and color.

---

## Name

```
KoColor
```

## Subtitle

```
Makeup expiry & color matching
```

## Promotional text

You can change this at any time without a new build.

```
Snap a product's label and Apple Intelligence fills in the details, on your device. Know what's expired, what to use first, and what goes with your outfit.
```

## Keywords

App Store search already indexes the words in the name and subtitle, so they aren't repeated here.

```
beauty,vanity,skincare,cosmetics,lipstick,wardrobe,closet,outfit,palette,shade,pao,organizer,style
```

## Description

```
Your makeup, skincare and clothes, and the colors that go together.

KoColor keeps track of everything in your vanity and wardrobe: what's open, what's expiring, what it cost per use, and what goes with what.

SNAP THE LABEL
• Photograph a product and KoColor reads the label for you
• Apple Intelligence fills in the name, brand, type and shade, right on your device
• The open-jar symbol (like 12M), the expiry date and the size are read too
• The product's color is picked from the photo

KNOW WHAT'S EXPIRED
• Shelf life starts the first time you use a product
• Use First shows what's expired or expiring within 30 days
• Use Within and the date on the package, whichever comes first
• Typical shelf lives for every kind of product, so you don't have to look them up

DISCOVER THE KOCOLOR CATALOG
• Browse curated packs of makeup, skincare, hair care and clothes
• Search by product, shade or brand
• Add what you own with its shade, size and shelf life already filled in
• Browse offline once a pack is downloaded

WHAT GOES WITH IT?
• Photograph an outfit or pick a color
• See what you own that matches, grouped by color harmony: neutrals, similar shades, complements and more
• Works across makeup and clothes

GET YOUR MONEY'S WORTH
• Swipe to count a use
• Add a price and see the cost per use go down

PRIVATE BY DESIGN
• No account, no ads, no analytics and no tracking
• Your collection and photos stay on your device
• Labels and colors are read on your device; photos are never uploaded
• The catalog is a plain download that carries nothing about you

For iPhone and iPad. Label reading with Apple Intelligence needs a device that supports it; on other devices, KoColor still reads the open-jar symbol, expiry date and size.

Expiry dates are estimates. Always check the package, and check ingredients if you have allergies.

Questions? Email Developer@ZoeWave.com.
```

## Category

* **Primary:** Lifestyle
* **Secondary:** Productivity

## URLs

| Field | URL |
|---|---|
| Support URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/kocolor/Support.md |
| Marketing URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/kocolor/README.md |
| Privacy Policy URL | https://github.com/developerY/ProBase-iOS/blob/main/docs/kocolor/PrivacyPolicy.md |

## App Privacy

Answer **"No, we do not collect data from this app."** The result is **Data Not Collected**.

Why this is accurate:
* KoColor has no account, servers for user data, analytics, ads or third-party SDKs. The collection, photos and settings stay on the device.
* Photos are read on the device by Vision and the on-device Apple Intelligence model. They're never uploaded.
* The only network requests download the public KoColor catalog (a signed manifest, pack files and product photos) from cdn.kocolor.com, or kocolor-cdn.pages.dev if that fails. The requests carry no identifier, account, search terms or anything about the collection. Apple counts data as "collected" only when it's kept longer than needed to serve the request.

If the catalog servers keep IP addresses in logs or run analytics (see *Before you submit*), answer **Yes** instead and declare **Identifiers › Device ID: No; Usage Data › Product Interaction: No; Other Data › Other Data Types** is not needed either. Declare only what is kept: for IP-based logs, **Location › Coarse Location**, not linked to the user, not used for tracking, purpose **App Functionality**.

`KoColor/PrivacyInfo.xcprivacy` declares no tracking, no tracking domains and no collected data. KoColor uses no required-reason APIs (it stores everything with SwiftData and doesn't use UserDefaults, file timestamps or disk space APIs).

## Age rating

Answer **None** to every content question, and **No** to unrestricted web access, user-generated content and messaging. This gives **4+**.

The catalog is downloaded, so its content can change without an app update. Keep it to products suitable for a 4+ rating, or revisit these answers.

## Export compliance

`ITSAppUsesNonExemptEncryption` is `NO` in the build. KoColor uses HTTPS through the system and Apple's CryptoKit only to check the catalog's signatures and hashes (authentication, which is exempt), so App Store Connect won't ask about encryption.

## App Review notes

```
KoColor has no account or sign-in. Everything works offline except Discover, which downloads the public KoColor catalog from cdn.kocolor.com.

To try it:
1. Vanity: tap Add Item, then Take Photo or Choose Photo and photograph any makeup or skincare package. KoColor reads the label on the device and fills in the name, brand, type, shade, size and "Use Within" (the open-jar symbol, like 12M). On devices without Apple Intelligence it fills in only the open-jar symbol, expiry date and size. Tap Save.
2. Swipe right on an item to count a use; the first use starts its shelf life. Expired items appear under Use First.
3. Discover: open a pack, tap a product and tap Add to Vanity.
4. Match: tap the color circle (or Camera, Photo or Mine) to pick a color and see which of your items go with it.

The camera is used only when you tap Take Photo or Camera. Photos from the library are chosen with the system photo picker, so KoColor never has access to the whole library. Photos are read on the device and never uploaded.

Prices shown in Discover are the catalog's list prices in US dollars, for reference; KoColor doesn't sell anything and has no purchases.
```

## Screenshots

Taken on iOS 27.3 simulators with the built-in sample collection and the live catalog. The status bar is set to 9:41.

| Folder | Device | Size |
|---|---|---|
| `screenshots/iphone/` | 6.9-inch iPhone | 1320 × 2868 |
| `screenshots/ipad/` | 13-inch iPad | 2064 × 2752 |

Order:

1. `01-vanity.png`: Use First with an expired mascara, and the collection by kind
2. `02-discover.png`: the catalog's packs (retake once the production catalog is live)
3. `03-match.png`: what goes with an ivory top, grouped by harmony
4. `04-read-label.png` (iPhone only): a new item filled in from a label photo by Apple Intelligence
5. `05-vanity-dark.png` (iPhone) and `05-match-dark.png` (iPad): dark mode

The label in `04-read-label.png` is a made-up product ("Lumière Velvet Matte Lipstick") drawn for the screenshot, not a real brand.

### Retaking screenshots

Run a Debug build with these environment variables (in the scheme, or with `SIMCTL_CHILD_` and `xcrun simctl launch`):

| Variable | Value |
|---|---|
| `KoColorSampleData` | `1`: a sample collection kept in memory only. The saved collection isn't touched |
| `KoColorTab` | `vanity`, `discover`, `match` or `settings` |
| `KoColorMatchColor` | A hex color without `#`, such as `E8DCC8`, to open Match with that color chosen |

None of this works in Release builds. Set the status bar with `xcrun simctl status_bar <device> override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3`.

For `04-read-label.png`, add a photo of a product label to the simulator (`xcrun simctl addmedia`), then Add Item › Choose Photo, wait for "Filled in from the label", and pick the product's color from the swatches (the Simulator can't cut out the product to pick it).
