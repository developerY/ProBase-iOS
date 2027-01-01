# Privacy Policy for KoColor (iPhone and iPad)

**Effective date:** January 1, 2027

**ZoeWave** ("we", "us" or "our") makes **KoColor**, a beauty and wardrobe app for iPhone and iPad. This policy explains what happens to your information when you use KoColor on Apple devices.

**In short:** KoColor has no account, no ads and no analytics. Your collection and photos stay on your device, and photos are read on your device, never uploaded. The only thing KoColor downloads is the public KoColor catalog, and those downloads carry nothing about you. ZoeWave never receives your data.

---

### 1. What KoColor stores, and where

KoColor stores the following on your device, in the app's own private storage:

* **Your collection:** each item's name, brand, kind, color, notes, price, dates (added, opened, the expiry date on the package), shelf life after opening, and how many times you've used it
* **Item photos:** the photos you add to items, as small copies made by KoColor
* **The downloaded catalog:** the catalog's pack files, kept in the app's cache so Discover works offline. iOS may clear the cache at any time

This data isn't sent to ZoeWave. iOS encrypts app storage on the device (Data Protection) when you use a passcode.

**Backups:** like other app data, your collection and photos are included in your device backups if you use iCloud Backup or back up to a computer. Those backups are handled by Apple under your Apple Account and Apple's privacy policy. ZoeWave can't access them.

---

### 2. The KoColor catalog

Discover shows the **KoColor catalog**: packs of products with their photos, shades, sizes, list prices and ingredients or materials.

* KoColor downloads the catalog from **cdn.kocolor.com**, or from **kocolor-cdn.pages.dev** if that fails. Both serve the same public files.
* These are plain downloads of public files: the catalog's table of contents, the packs you open, and product photos. The requests contain no account, device identifier, search terms or anything about your collection. Searching the catalog happens on your device.
* As with any internet request, the servers see your device's IP address and the file requested. The catalog is delivered through Cloudflare, a content delivery network, which handles requests under its own [privacy policy](https://www.cloudflare.com/privacypolicy/).
* Every download is checked against KoColor's digital signature before it's used, so a changed or damaged file is never shown.
* When you add a catalog product to your vanity, KoColor downloads its photo and saves a copy with the item. Nothing is sent back about what you added.

---

### 3. Reading photos on your device

KoColor reads your photos on your device. Photos are never uploaded for this, to ZoeWave or anyone else.

* **Colors:** KoColor finds the main colors in a photo, and uses Apple's Vision framework to pick out the product from its background.
* **Labels:** when you add a photo of a product, Apple's Vision framework reads the printed text, and the on-device **Apple Intelligence** model picks out the name, brand, kind, shade, size and fabric. KoColor's own rules read the open-jar symbol (like 12M), the expiry date and the size. This all runs on your device. KoColor doesn't use Apple's Private Cloud Compute or any other online service to read photos.
* **Match:** photos you use in Match are read for their colors and not kept.

---

### 4. Camera and photos

* **Camera:** KoColor uses the camera only when you tap **Take Photo** or **Camera**. iOS asks for your permission the first time.
* **Photo library:** KoColor uses the system photo picker. It receives only the photos you choose, and never has access to the rest of your library, so it doesn't ask for photo library permission.

---

### 5. What we collect

**None.** ZoeWave doesn't collect personal data through KoColor. It has:

* no account or sign-in
* no servers that receive your data; its only network requests are the catalog downloads described above
* no analytics, advertising or tracking SDKs
* no advertising identifier, and no tracking across apps or websites

**Crash reports:** if you choose in iOS Settings to share analytics with app developers, Apple may send ZoeWave anonymous crash reports and usage statistics. Apple collects these, not KoColor, and you can turn this off at any time in **Settings › Privacy & Security › Analytics & Improvements**.

---

### 6. Permissions

| Permission | Why |
|---|---|
| Camera | Only when you tap Take Photo or Camera, to photograph a product or outfit |

KoColor doesn't ask for access to your contacts, location, microphone, health data, notifications or whole photo library.

---

### 7. Deleting your data

* Delete an item by swiping left on it in **Vanity**, or with **Delete** on the item's screen.
* Delete every item and photo with **Settings › Delete All Items**.
* Delete the downloaded catalog with **Settings › Clear Downloaded Catalog**.
* Delete **all** of KoColor's data by deleting the app from your device.
* Copies of KoColor's data in your iCloud or computer backups are deleted when you delete those backups.

Because ZoeWave never receives your data, there is nothing for us to delete on our side.

---

### 8. Product information

Expiry dates and shelf lives in KoColor are estimates, and details read from photos can be wrong. Catalog details such as ingredients and prices come from the catalog and can be incomplete or out of date; prices are list prices in US dollars, for reference only. Always check the package, and check ingredients carefully if you have allergies or sensitive skin.

---

### 9. Children's privacy

KoColor doesn't collect personal information from anyone, including children.

---

### 10. Changes to this policy

If a future version of KoColor changes how it handles data, for example by adding syncing, accounts or a different catalog service, we will update this policy before that version is released and change the effective date above.

---

### 11. Contact

* **Email:** Developer@ZoeWave.com
* **This policy online:** https://github.com/developerY/ProBase-iOS/blob/main/docs/kocolor/PrivacyPolicy.md
