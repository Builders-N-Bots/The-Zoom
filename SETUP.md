# Magnifier — setup & build (Galaxy S8, Android 9 / API 28)

> **The project in this repo is already created and configured.** Steps 1–4
> below are the original from-scratch notes, kept for reference, with
> corrections marked. To build, jump to step 5 or just use the
> `Build APK` GitHub Actions workflow.

## 1. Create the project

```bash
cd ~/projects
flutter create --org com.loomi --project-name magnifier magnifier
cd magnifier
```

## 2. Drop in the files

- Replace `pubspec.yaml` with the one provided.
- Replace `lib/main.dart` with the one provided.

Then pull the packages:

```bash
flutter pub get
```

## 3. Set minSdk

Open `android/app/build.gradle` (or `build.gradle.kts` on newer Flutter).

Find the `defaultConfig` block and set:

```kotlin
minSdk = 24
```

- **Corrected:** minSdk 21 does *not* work. `camera` pulls in
  `camera_android_camerax`, which declares `minSdk = 23`, so 21 fails the
  Android manifest merge before it compiles anything. This project uses 24
  (Flutter's own default) — still far below the S8's API 28.
- `targetSdk` and `compileSdk` are left at `flutter.targetSdkVersion` /
  `flutter.compileSdkVersion`. Those track whatever Flutter's toolchain has
  been tested against with this plugin set, which is safer than pinning 34.

## 4. Add permissions

Open `android/app/src/main/AndroidManifest.xml`.

Paste these **above** the `<application>` tag:

```xml
<uses-permission android:name="android.permission.CAMERA" />
<uses-feature android:name="android.hardware.camera" android:required="true" />
<uses-feature android:name="android.hardware.camera.flash" android:required="false" />
```

Optional — keeps the app landscape-friendly and stops the status bar stealing space. Not required.

## 5. Test on the phone first

Plug in the S8 with USB debugging on, then:

```bash
flutter devices          # confirm the S8 shows up
flutter run              # hot-reload build, slow but debuggable
```

- Grant the camera permission when Android prompts.

## 6. Build the release APK

```bash
flutter build apk --release
```

- Output lands at `build/app/outputs/flutter-apk/app-release.apk`.
- Install it directly with `adb install -r build/app/outputs/flutter-apk/app-release.apk`.

Optional smaller build (S8 is 64-bit ARM):

```bash
flutter build apk --release --target-platform android-arm64
```

---

## What's in it

| Control | Behaviour |
|---|---|
| Pinch on preview | Digital zoom, 1x up to the sensor max (~4x on S8) |
| Zoom slider | Same thing, one-handed |
| Tap preview | Focus and meter on that spot (white ring) |
| Long-press preview | Lock focus + exposure on that spot (amber ring); tap anywhere or the badge to unlock |
| Light | Torch on/off |
| Freeze | Snaps a still and holds it — then pinch that still for extra zoom |
| Brightness slider | App-level screen brightness |
| Detail | Contrast boost on the live view; also sharpens the freeze frame (saved, persisted) |
| Save | Saves the freeze frame (sharpened if Detail is on) to the Gallery, album "Magnifier" |
| Rotate | Turns the view 90° clockwise each tap (live and frozen) |
| Hide | Hides the controls and system bars; the faint eye button top-right brings them back |

Everything (zoom, torch, brightness, rotation, the frozen image) is written to
`SharedPreferences` and restored on next launch. Screen stays awake while the
app is open.

## Known gotchas

- **`screen_brightness` API drift — this one bit, and is now fixed.** The
  original `^1.0.1` pin could not build at all: `screen_brightness_android`
  1.0.1 compiles against `android-31`, while the AndroidX libraries it pulls
  in now require compileSdk 33–34+, so `assembleRelease` failed. The pubspec
  is on `^2.1.11` (compiles against 36), and `_applyBrightness()` accordingly
  calls `setApplicationScreenBrightness(v)` — `setScreenBrightness` still
  exists in 2.x but is `@Deprecated`, which is enough to fail `flutter analyze`.
  Do not pin this back to 1.x.
- **Release APK is signed with the debug key.** That is what `flutter create`
  sets up, and it is fine for sideloading onto your own phone. It is not
  suitable for the Play Store.
- **Digital zoom is a crop.** Past ~3x on the S8 it gets soft. The Freeze
  button is the better move for detail: capture at 1–2x, then pinch the still.
- **Camera restarts on resume.** Backgrounding the app disposes the camera
  (Android requires it); it re-initialises with your saved zoom on return.


## Building without a local Android SDK

Push to any branch and the `Build APK` workflow
(`.github/workflows/build-apk.yml`) analyzes, tests and builds a release
arm64 APK on GitHub's runners and publishes it as a pre-release. On the
repo page open **Releases**, pick the newest `Magnifier APK #…`, download the
`.apk` under Assets, and install it. (It used to upload an Actions artifact,
but those count against the account's storage quota, which filled up.)
