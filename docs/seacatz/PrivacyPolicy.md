# Privacy Policy for SeaCatz (iPhone and iPad)

**Effective date:** December 31, 2026

**ZoeWave** ("we", "us" or "our") makes **SeaCatz**, an ocean conditions app for water sports on iPhone and iPad. This policy explains what happens to your information when you use SeaCatz on Apple devices.

**In short:** SeaCatz has no account, no servers of its own, no ads and no analytics. Your spots and settings stay on your device. To get conditions, SeaCatz sends a spot's coordinates to the Open-Meteo forecast service, and to Apple WeatherKit to check for official weather alerts. Maps and place search come from Apple Maps. ZoeWave never receives any of it.

---

### 1. What SeaCatz stores, and where

SeaCatz stores the following on your device, in the app's own private storage:

* **Your spots:** each spot's name, region, latitude and longitude, and which spot is selected
* **Settings:** your sport, your units, and whether you've seen the welcome notice
* **Saved conditions:** the last forecast for each spot, so SeaCatz can show it when you're offline. It's kept in the app's cache, which iOS may clear at any time

This data isn't sent to ZoeWave. iOS encrypts app storage on the device (Data Protection) when you use a passcode.

**Backups:** like other app data, your spots and settings are included in your device backups if you use iCloud Backup or back up to a computer. Those backups are handled by Apple under your Apple Account and Apple's privacy policy. ZoeWave can't access them.

---

### 2. Forecasts from Open-Meteo

To show conditions, SeaCatz requests weather and marine forecasts from **Open-Meteo** (open-meteo.com), a forecast service run by a third party.

* Each request contains the spot's **latitude and longitude** (to four decimal places, about 10 meters) and the forecast settings SeaCatz needs. It contains no name, account, device identifier or other information about you.
* As with any internet request, Open-Meteo's servers see your device's IP address. Open-Meteo's handling of requests is covered by its own [terms and privacy policy](https://open-meteo.com/en/terms).
* SeaCatz requests forecasts for the spots you open, whether they're your own spots or the built-in ones. If you save a spot at your current location, its coordinates are sent when you open it.

---

### 3. Official alerts from Apple WeatherKit

To show government weather alerts for a spot, SeaCatz asks **Apple WeatherKit**, Apple's weather service.

* Each request contains the spot's **latitude and longitude**, rounded to four decimal places (about 10 meters), and asks only for alerts. It contains no name, account or other information about you. WeatherKit uses a token that identifies the SeaCatz app to Apple, not you.
* Apple handles these requests under its own privacy policy, and ZoeWave can't see them.
* Alerts are kept in memory only while SeaCatz is open, and checked again the next time.

---

### 4. Maps, place search and your location

* **Maps and search:** the Spots map, place search and place names come from **Apple Maps**. What you type in the search field, and the places you tap on the map, are sent to Apple to find places and their names. Apple handles this under its own privacy policy, and ZoeWave can't see it.
* **Your location (optional):** SeaCatz asks for your location only when you tap the location button on the Spots map, and only while you're using the app ("While Using the App"). It's used once, to suggest a spot where you are. It isn't tracked, isn't used in the background, and isn't stored unless you save that spot. You can turn location access off at any time in **Settings › Privacy & Security › Location Services › SeaCatz**, and still search for spots or drop pins.

---

### 5. What we collect

**None.** ZoeWave doesn't collect personal data through SeaCatz. It has:

* no account or sign-in
* no servers of its own; its only network requests are to Open-Meteo, Apple WeatherKit and Apple Maps, as described above
* no analytics, advertising or tracking SDKs
* no advertising identifier, and no tracking across apps or websites

**Crash reports:** if you choose in iOS Settings to share analytics with app developers, Apple may send ZoeWave anonymous crash reports and usage statistics. Apple collects these, not SeaCatz, and you can turn this off at any time in **Settings › Privacy & Security › Analytics & Improvements**.

---

### 6. Permissions

| Permission | Why |
|---|---|
| Location (While Using the App) | Only when you tap the location button on the Spots map, to add a spot where you are |

SeaCatz doesn't ask for access to your contacts, photos, camera, microphone, health data or notifications.

---

### 7. Deleting your data

* Delete a spot by swiping left on it in **Spots › Saved Spots**.
* Remove all your own spots with **Settings › Reset Spots**.
* Delete saved conditions with **Settings › Clear Saved Conditions**.
* Delete **all** of SeaCatz's data by deleting the app from your device.
* Copies of SeaCatz's data in your iCloud or computer backups are deleted when you delete those backups.

Because ZoeWave never receives your data, there is nothing for us to delete on our side.

---

### 8. Safety

SeaCatz matches forecasts to sport rules to help you plan. It isn't a safety service. Official alerts from Apple Weather don't cover every hazard or every area, and forecasts can be wrong. Always check official warnings and local conditions before going on the water.

---

### 9. Children's privacy

SeaCatz doesn't collect personal information from anyone, including children.

---

### 10. Changes to this policy

If a future version of SeaCatz changes how it handles data, for example by adding syncing or a different forecast or alert service, we will update this policy before that version is released and change the effective date above.

---

### 11. Contact

* **Email:** Developer@ZoeWave.com
* **This policy online:** https://github.com/developerY/ProBase-iOS/blob/main/docs/seacatz/PrivacyPolicy.md
