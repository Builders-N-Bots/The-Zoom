**STATUS: v1.0.0 being prepared for Google Play. Works on a Galaxy S8 (sideloaded); not yet on the store. See [STATUS.md](STATUS.md).**

# The Zoom

A free phone magnifier for reading from a distance. Point an Android phone at a book, a page or a circuit board, zoom in, and read it on the screen.

I built it because I couldn't read my drawing books clearly from where I sit. It runs on an old Samsung Galaxy S8 that now lives on a stand next to my desk. It is my first public repo.

<p>
  <img src="docs/screenshots/circuit-board-4x.jpg" alt="The Zoom at 4.1x on a circuit board, with the zoom and brightness sliders and the Light, Live, Rotate and Hide buttons" width="300">
</p>

## What it does

- **Zoom:** pinch, or use the slider. It goes as far as the phone's camera allows.
- **Light:** turns the phone's torch on for dim pages.
- **Brightness:** sets the screen brightness from inside the app.
- **Freeze:** holds the current picture still, so you can look at it while you draw or work. Tap **Live** to go back.
- **Focus:** tap a spot to focus there. Long-press to lock focus and exposure, so the picture stays sharp when the phone or the page moves a little. Tap again to release.
- **Detail:** raises the contrast so pencil lines stand out, and sharpens a frozen picture.
- **Save:** saves the frozen picture to your Gallery, in a "Magnifier" album. Only when you tap it.
- **Rotate:** turns the view a quarter turn at a time, for a phone mounted sideways.
- **Hide:** hides the controls and the status bar to show the whole picture. A faint button in the corner brings them back.
- The screen stays on while it runs. It remembers zoom, light, brightness, rotation, Detail and a frozen picture for next time.

## Privacy, in one line

No accounts, no ads, no tracking, and no internet permission at all: nothing you point the camera at ever leaves your phone. Full policy: [PRIVACY.md](PRIVACY.md).

## Install it

- **Google Play:** coming soon.
- **Now:** open the newest successful run of the **Build APK** workflow under this repo's Actions tab, download the APK artifact, open it on the phone and allow the install. Needs Android 7.0 or newer; built for 64-bit phones (arm64).

## License: free to use, not to sell

This code is **source-available under the [PolyForm Noncommercial License 1.0.0](LICENSE.md)**.

- **You may** download it, read it, build it, change it, and share it, for any noncommercial purpose: personal use, study, hobby projects, schools, charities, public bodies.
- **You may not** sell it, resell it, or use it in an app, product or service that makes money (paid apps, ads, subscriptions, in-app purchases, client work).
- This is **not "open source"** in the OSI sense, because open-source licenses must allow commercial use. It is free and open to read, but not free to profit from.
- Want to use it commercially? Ask: open an issue on this repo.

Third-party packages keep their own licenses: mostly BSD-3-Clause (Flutter and its plugins), MIT, and Apache-2.0 (AndroidX CameraX, Guava); `dbus`, used only on Linux, is MPL-2.0. See `pubspec.lock` for the list.

## Build it yourself

- Every push runs the **Build APK** workflow: analyze, test, a release APK and an app bundle, as downloadable artifacts.
- Locally, with Flutter and Java 17: `flutter pub get`, then `flutter build apk --release --target-platform android-arm64`. Notes and known gotchas: [SETUP.md](SETUP.md).
- What the app must and must not do: [SPEC.md](SPEC.md). Google Play answers: [docs/play-store/CHECKLIST.md](docs/play-store/CHECKLIST.md); Console steps: [docs/play-store/HANDOFF.md](docs/play-store/HANDOFF.md).

## Built with

Flutter, with the `camera`, `screen_brightness`, `wakelock_plus`, `shared_preferences`, `gal` and `image` packages. Written with Claude by [Builders n Bots](https://buildersnbots.com).
