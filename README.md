# The Zoom

A phone magnifier for reading from a distance. Point an Android phone at a book, a page or a circuit board, zoom in, and read
it on the screen.

I built it because I couldn't read my drawing books clearly from where I sit. It runs on an old Samsung Galaxy S8 that now
lives on a stand next to my desk.

<p>
  <img src="docs/screenshots/circuit-board-4x.jpg" alt="The Zoom at 4.1x on a circuit board, with the zoom and brightness sliders and the Light, Live, Rotate and Hide buttons" width="300">
</p>

## What it does

- **Zoom:** pinch, or use the slider. It goes as far as the phone's camera allows.
- **Light:** turns the phone's torch on for dim pages.
- **Brightness:** sets the screen brightness from inside the app.
- **Freeze:** holds the current picture still, so you can look at it while you draw or work. Tap **Live** to go back.
- **Focus:** tap a spot to focus there, as in the camera app. Long-press to lock focus and exposure, so the picture stays
  sharp when the phone or the page moves a little. Tap again to release.
- **Detail:** raises the contrast so pencil lines stand out, and sharpens a frozen picture.
- **Save:** saves the frozen picture to the Gallery, in a "Magnifier" album.
- **Rotate:** turns the view a quarter turn at a time, for a phone mounted sideways.
- **Hide:** hides the controls and the phone's status bar to show the whole picture. A faint button in the corner brings them
  back.
- The screen stays on while it runs. It remembers zoom, light, brightness, rotation, Detail and a frozen picture for next time.

## Install it

1. On the Android phone, open this repo's [Releases](https://github.com/Builders-N-Bots/The-Zoom/releases) page.
2. Download the newest `.apk` file.
3. Open it. Android asks to allow installs from your browser or file app the first time; allow it, then install.
4. Open **Magnifier** and allow the camera.

Needs Android 7.0 or newer. Tested on a Galaxy S8 (Android 9). The APK is built for 64-bit phones (arm64), which is almost
every phone from the last several years.

## Build it yourself

It's a Flutter app. Every push builds a release APK on GitHub Actions (`.github/workflows/build-apk.yml`) and publishes it as a
pre-release.

To build on your own machine with Flutter and Java 17 installed:

```bash
flutter pub get
flutter build apk --release --target-platform android-arm64
```

The APK lands in `build/app/outputs/flutter-apk/app-release.apk`. `SETUP.md` has the original setup notes and the fixes needed
along the way (minSdk, the screen brightness package, the storage permission).

## Built with

Flutter, with the `camera`, `screen_brightness`, `wakelock_plus`, `shared_preferences`, `gal` and `image` packages. Written with
Claude by [Builders n Bots](https://buildersnbots.com).
