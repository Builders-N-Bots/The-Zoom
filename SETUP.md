# Magnifier — setup & build (Galaxy S8, Android 9 / API 28)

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

```gradle
minSdkVersion 21
targetSdkVersion 34
```

- 21 is what the `camera` plugin needs; the S8 runs 28, so you're well clear.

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
| Tap preview | Refocus on that point |
| Light | Torch on/off |
| Freeze | Snaps a still and holds it — then pinch that still for extra zoom |
| Brightness slider | App-level screen brightness |

Everything (zoom, torch, brightness, the frozen image) is written to
`SharedPreferences` and restored on next launch. Screen stays awake while the
app is open.

## Known gotchas

- **`screen_brightness` API drift.** If the build errors on
  `setScreenBrightness`, your plugin version renamed it — change that one line
  in `_applyBrightness()` to `setApplicationScreenBrightness(v)`.
- **Digital zoom is a crop.** Past ~3x on the S8 it gets soft. The Freeze
  button is the better move for detail: capture at 1–2x, then pinch the still.
- **Camera restarts on resume.** Backgrounding the app disposes the camera
  (Android requires it); it re-initialises with your saved zoom on return.
