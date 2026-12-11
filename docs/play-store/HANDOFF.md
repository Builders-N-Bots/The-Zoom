# Handoff: put The Zoom on Google Play (for Muse, or whoever is in Play Console)

Written 2026-12-11 by Claude (factory lead) for Loomi. Every answer comes from `CHECKLIST.md` in this folder; do not invent new ones.

## Where things are
- Code: `main` of this repo. App ID `com.buildersnbots.thezoom` (permanent after the first upload). Version 1.0.0 (versionCode 1). Target API 36.
- Build: GitHub Actions workflow **Build APK** on `main`. Artifacts: the APK and an app bundle (`.aab`).
- Answers for every Console form: [CHECKLIST.md](CHECKLIST.md). Privacy policy URL: `https://github.com/Builders-N-Bots/The-Zoom/blob/main/PRIVACY.md`.
- Screenshot to start from: `docs/screenshots/circuit-board-4x.jpg`.

## Blocker first: the upload key (Loomi's hands)
The bundle CI builds today is named `the-zoom-aab-DEBUG-SIGNED-not-for-play`. Play will reject it. Before any upload:
1. On Loomi's PC, with Loomi present, create an upload key with Java's `keytool` (Android Studio ships one):
   `keytool -genkeypair -v -keystore the-zoom-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
2. Keep the `.jks` file and both passwords somewhere safe and backed up (a password manager). Never put them in chat, email, a repo or the board.
3. In GitHub: repo **Settings > Secrets and variables > Actions**, add four secrets:
   - `UPLOAD_KEYSTORE_BASE64`: the `.jks` file as base64 (PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("the-zoom-upload.jks"))`).
   - `UPLOAD_STORE_PASSWORD`, `UPLOAD_KEY_ALIAS` (`upload`), `UPLOAD_KEY_PASSWORD`.
4. Re-run **Build APK** on `main`. The artifact is now `the-zoom-release-aab-UPLOAD-SIGNED`. Download that `.aab`.

## In Play Console, in this order
1. **Create app:** name "The Zoom: Camera Magnifier", default language English, **App**, **Free**, accept the declarations.
2. **App signing:** accept **Play App Signing** (Google keeps the app signing key; ours is only the upload key).
3. **Policy > App content:** fill every section exactly as CHECKLIST.md says (privacy policy, ads = no, app access = all available, content rating, target audience 18+, news/government/financial/health = no, advertising ID = no).
4. **Data safety:** "Does your app collect or share any of the required user data types?" = **No**. Preview must say "No data collected" and "No data shared". Do not tick anything else.
5. **Store listing:** use the name, short and full description in CHECKLIST.md. Category Tools. Contact email: ask Loomi (it is public). Upload icon 512x512, feature graphic 1024x500, 2-8 screenshots. No medical claims.
6. **Testing > Closed testing:** create a track, upload the UPLOAD-SIGNED `.aab`, add at least **12 testers** (email list or Google Group), roll out, and send testers the opt-in link. They must stay opted in **14 days in a row**.
7. **After 14 days:** Dashboard > **Apply for production** and answer the questions about the test honestly.
8. **Production release:** only with Loomi's yes in Loomi's own chat. Going public is Loomi's call, not ours.

## Stop and ask Loomi if
- Console asks for any permission declaration other than the ones above, or flags a permission: the build should only request CAMERA and WRITE_EXTERNAL_STORAGE (Android 10 and below). Do not change the code to get past it; report it.
- Any Data safety or App content answer seems not to fit: report it, don't guess.
- Anything costs money.

## Report back
Post a short note to Loomi: what was submitted, which track, tester count, the date the 14 days end, and anything Console flagged.
