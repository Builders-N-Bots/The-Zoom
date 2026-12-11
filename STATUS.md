# STATUS: The Zoom

Updated 2026-12-11.

## Works (verified by Loomi on a Galaxy S8, sideloaded APK)
- Live zoom, tap to focus, torch, freeze-frame with pinch zoom, brightness, settings restored on launch.
- Camera features branch (Detail, Save to Gallery, focus lock, rotate, hide): built green in CI on 2026-10-03; which build is on the S8 now is not recorded.

## Built for release, not yet verified on a device
- New app ID `com.buildersnbots.thezoom`, name "The Zoom", target API 36.
- Permissions: CAMERA, plus storage on Android 10 and below for Save; backup and device transfer turned off.
- Upload-key signing (from `android/key.properties` or CI secrets) and the app bundle (`.aab`) build.

## Missing before the store
- Upload key created and stored as repo secrets (Loomi).
- Play Console account, store listing, screenshots, closed test with 12 testers for 14 days (Loomi).
- Polariscope verdict on the store disclosures: see the PR.

## Known limits
- No automated test touches the camera; the two unit tests only compile the widget tree.
- Brightness errors on some phones are ignored on purpose (the app still works without it).
