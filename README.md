**STATUS: v1.0.0 being prepared for Google Play. Works on a Galaxy S8 (sideloaded); not yet on the store. See [STATUS.md](STATUS.md).**

# The Zoom

A free camera magnifier for Android. Point your phone at a book, a drawing or a sign across the room and read it.

I built it because my eyes are bad and I wanted to see my drawing books from a distance. It is my first public repo.

## What it does

- **Zoom**: pinch the picture or use the slider, from 1x up to whatever your camera allows.
- **Tap to focus** on the part you want sharp.
- **Light**: turns on the phone's torch.
- **Freeze**: holds a still picture so you can pinch in further and look closely.
- **Brightness**: sets the screen brightness for this app only.
- The screen stays on while the app is open, and your settings come back next time.

## Privacy, in one line

No accounts, no ads, no tracking, and no internet permission at all: nothing you point the camera at ever leaves your phone. Full policy: [PRIVACY.md](PRIVACY.md).

## License: free to use, not to sell

This code is **source-available under the [PolyForm Noncommercial License 1.0.0](LICENSE.md)**.

- **You may** download it, read it, build it, change it, and share it, for any noncommercial purpose: personal use, study, hobby projects, schools, charities, public bodies.
- **You may not** sell it, resell it, or use it in an app, product or service that makes money (paid apps, ads, subscriptions, in-app purchases, client work).
- This is **not "open source"** in the OSI sense, because open-source licenses must allow commercial use. It is free and open to read, but not free to profit from.
- Want to use it commercially? Ask: open an issue on this repo.

Third-party packages keep their own licenses: mostly BSD-3-Clause (Flutter and its plugins), MIT, and Apache-2.0 (AndroidX CameraX, Guava); `dbus`, used only on Linux, is MPL-2.0. See `pubspec.lock` for the list.

## Build it yourself

- Push to any branch and the **Build APK** GitHub Actions workflow analyzes, tests and builds a release APK and app bundle; download them from the run's **Artifacts**.
- Or locally: `flutter pub get`, then `flutter build apk --release`. Details and known gotchas: [SETUP.md](SETUP.md).
- What the app must and must not do: [SPEC.md](SPEC.md). Google Play answers: [docs/play-store/CHECKLIST.md](docs/play-store/CHECKLIST.md).
