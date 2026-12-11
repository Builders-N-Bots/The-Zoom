# Google Play Console checklist: The Zoom 1.0.0

Every answer below comes from the code, with the evidence named. If the code changes, re-check this file (SPEC.md rules 1-5).
Checked 2026-12-11 against Google's help pages linked at the bottom.

## Evidence (what the app really does)

| Claim | Evidence |
|---|---|
| Permissions are CAMERA, plus WRITE_EXTERNAL_STORAGE on Android 10 and below only | `android/app/src/main/AndroidManifest.xml` declares CAMERA and WRITE_EXTERNAL_STORAGE `maxSdkVersion=29` (Save to Gallery via `gal`, which writes by file path through API 29; `tools:replace` lifts camerax's cap of 28). It removes RECORD_AUDIO (added by `camera_android_camerax` 0.6.30) and READ_EXTERNAL_STORAGE (added by the manifest merger; found by the CI gate on 2026-12-11, run 48845629782). `gal`'s own manifest declares nothing. Other plugins (`wakelock_plus` 1.8.0, `screen_brightness_android` 2.1.6, `shared_preferences_android` 2.4.28, `package_info_plus` 10.2.1, and `jni`/`jni_flutter` 1.0.3, which `path_provider_android` 2.3.1 uses instead of its own Android code) declare no permissions in their `src/main` manifests. CI step "Check release permissions" fails the build if the merged release APK asks for anything else, or if the storage cap is not 29. |
| No internet | INTERNET is only in `src/debug` and `src/profile` manifests (Flutter dev tools), not in release; the CI check above proves the release APK lacks it. `lib/main.dart` has no network code. |
| No SDKs that collect data | `pubspec.yaml` direct deps: camera, shared_preferences, path_provider, wakelock_plus, screen_brightness, gal (save to Gallery, on-device MediaStore), image (pure Dart sharpening). No Firebase, analytics, ads, crash reporting. |
| Data stays on device | `lib/main.dart`: settings in SharedPreferences; Freeze copies one picture to `getApplicationDocumentsDirectory()/frozen.jpg` (app-private) and deletes the camera plugin's temp copy in the app cache. Detail writes a sharpened copy beside it. **Save** (user tap only) adds the still to the phone's own Gallery via `gal`: that stays on the device, so it is not "collection". |
| No network in dependencies | `http` is only imported by `package_info_plus`'s web code; `package_info_plus` is pulled in by `wakelock_plus` for Linux only. No HttpURLConnection/Socket use in the plugins' Android code (Polariscope, 2026-12-11). |
| No backup off device | `allowBackup="false"` plus `res/xml/data_extraction_rules.xml` excludes cloud backup and device transfer. |
| No ads, no purchases | No ads SDK, no billing library in `pubspec.lock`. |

## App content (Policy > App content)

| Section | Answer | Why |
|---|---|---|
| Privacy policy | `https://github.com/Builders-N-Bots/The-Zoom/blob/main/PRIVACY.md` | Required even for apps that collect nothing. Live once the PR merges. |
| Ads | **No, my app does not contain ads** | No ads SDK. |
| App access | **All functionality is available without special access** | No login. |
| Content rating | Category **"Utility, Productivity, Communication, or Other"** (wording may differ slightly); answer **No** to every content question | Expect Everyone / PEGI 3. |
| Target audience | **18 and over** | Picking any age under 13 brings in the Families policy; the app is not made for children. |
| News app | **No** | |
| Government app | **No** | |
| Financial features | **My app doesn't provide any financial features** | |
| Health apps | Tick **none** of the health features | It is a magnifier, not a medical device. UNVERIFIED: if the form lists an accessibility or vision category, ask before ticking it. |
| Advertising ID | **No** | No AD_ID permission, no ads or analytics SDK. |
| Photo and video permissions | Not shown / not applicable | No READ_MEDIA_* or READ_EXTERNAL_STORAGE permission; the app only writes to the Gallery. |
| Foreground service | Not shown / not applicable | FOREGROUND_SERVICE_CAMERA is not in the release manifest (camera plugin 0.6.30 does not declare it). |

## Data safety form (exact clicks)

1. **Data collection and security:** "Does your app collect or share any of the required user data types?" **No**.
   - Google counts data as collected only if it is sent off the device. The camera picture, the frozen still, pictures saved to the Gallery and the settings never leave the phone, and the app has no internet permission.
2. The form then skips the data-type pages. Review the preview: it should say **"No data collected"** and **"No data shared with third parties"**.
3. Submit.

## Store settings

| Setting | Answer |
|---|---|
| App or game | App |
| Free or paid | **Free**. A free app can never be switched to paid, but in-app purchases can be added later, which fits the plan. |
| In-app products | None for 1.0.0 |
| Category | Tools |
| Countries | All |
| Contact email | Required and **shown publicly** on the listing. Use a business address, not a personal one (Loomi to pick). |

## Store listing text (draft, Loomi edits)

- **App name (30 max):** The Zoom: Camera Magnifier
- **Short description (80 max):** Zoom in on books, signs and drawings with your camera. Free, no ads, offline.
- **Full description:**

  > The Zoom turns your phone's camera into a simple magnifier.
  >
  > Pinch or slide to zoom. Tap to focus, or long-press to lock focus. Turn on the light in dim rooms. Press Freeze to hold a still picture and zoom in further, then Save it to your Gallery. Detail makes pencil lines stand out. Rotate the view for a phone on a stand, or hide the controls to see the whole picture. The screen stays on while you read, and the app remembers your settings.
  >
  > Made by someone with bad eyes who wanted to read drawing books from across the room.
  >
  > Free. No ads, no accounts, no tracking. The app has no internet access: what you point it at never leaves your phone.
  >
  > The source code is public on GitHub (Builders-N-Bots/The-Zoom), free for personal and noncommercial use.

- No medical claims ("treats", "for vision loss diagnosis", etc.). It is a magnifier.

## Graphics still needed (not in the repo yet)

- App icon 512x512 PNG; the launcher icon is still the Flutter default and should be replaced first.
- Feature graphic 1024x500.
- 2 to 8 phone screenshots (at least 320 px on the short side). `docs/screenshots/circuit-board-4x.jpg` is a real one to start from.

## Release rules that apply (checked 2026-12-11)

- New apps must target **API 36** (from 2026-08-31). This build pins `targetSdk = 36`. Source: https://support.google.com/googleplay/android-developer/answer/11926878
- Personal developer accounts made after 2023-11-13 must run a **closed test with at least 12 testers opted in for 14 days in a row** before production. Source: https://support.google.com/googleplay/android-developer/answer/14151465
- Data safety form and privacy policy are required even when no data is collected; data processed only on the device is not "collected". Source: https://support.google.com/googleplay/android-developer/answer/10787469
- Upload an **app bundle (.aab)** signed with your upload key; let Google Play App Signing hold the app signing key.
