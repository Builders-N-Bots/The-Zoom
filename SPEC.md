# SPEC: The Zoom

- **What:** a camera magnifier for Android. Free. Made for people with poor eyesight reading books, drawings and signs at a distance.
- **Who:** anyone with low vision or tired eyes; first user is Loomi (Galaxy S8, Android 9).
- **Platforms:** Android 7.0+ (minSdk 24), targets API 36. Flutter. No iOS build.
- **App ID:** `com.buildersnbots.thezoom` (permanent once on Google Play). Name: "The Zoom".
- **Price:** free. No ads. No in-app purchases in v1.0.0. Possible later: optional paid quality-of-life features (not designed yet; adding them changes the Play listing, Data safety form and PRIVACY.md in the same release).
- **License:** PolyForm Noncommercial 1.0.0 (source-available; no commercial use).

## Screens and parts
- One screen: live camera view (pinch zoom, tap focus) or a frozen still (pinch zoom up to 6x).
- Controls: zoom slider, brightness slider, Light button, Freeze/Live button.

## Rules (store disclosures depend on these; change one and update docs/play-store/CHECKLIST.md and PRIVACY.md in the same commit)
1. Release permissions are exactly `android.permission.CAMERA`. CI fails otherwise.
2. No INTERNET permission, no network code, no analytics, ads or crash-reporting SDKs.
3. Data stays in app-private storage: settings in SharedPreferences, one `frozen.jpg` in the app documents folder. The camera's temp capture in the cache is deleted after the copy.
4. Backup and device-to-device transfer are off (`allowBackup=false`, `data_extraction_rules.xml`).
5. No medical claims in the app or the store listing. It is a magnifier, not a medical device.

## Versions
- 1.0.0+1: first Google Play release (this spec).

## Open questions
- Store category: Tools (recommended) or Productivity.
- Icon and screenshots: the launcher icon is still the Flutter default.
