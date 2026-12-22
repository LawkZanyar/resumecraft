# ResumeCraft AI: setup guide

This guide takes a teammate from a fresh Windows PC to a running app: with sample data, against
local Firebase emulators, or against the team's live Firebase project, plus the job proxy, the push
Worker and the demo accounts.

## 1. Tools

| Tool | Version used by the team | Notes |
|---|---|---|
| Flutter | 3.38.2 (stable), Dart 3.10 | <https://docs.flutter.dev/get-started/install/windows/mobile> |
| Android Studio | latest stable | Installs the Android SDK, emulator and a JDK |
| Android SDK | platform 36, build-tools 36.1.0 | Accept licenses: `flutter doctor --android-licenses` |
| Java | 17 or newer (21 works) | Android Studio's bundled JBR is fine |
| Node.js | 20 or newer (24 used) | Firebase CLI, rules tests, seed scripts, proxy, push Worker |
| Firebase CLI | 14.x | `npm install -g firebase-tools` |
| FlutterFire CLI | 1.x | `dart pub global activate flutterfire_cli` (live mode only) |

Check with `flutter doctor -v`. Only the "Android toolchain" line needs to be green.

### Emulator

In Android Studio: **Device Manager > Create device > Medium Phone > a "Google Play" system image
(API 35 or 36)**. The Google Play image is needed for speech recognition and push notifications.

Useful emulator controls (the `...` button beside the emulator):

- **Virtual sensors**: rotate the device for "Tilt to swipe", or move it sharply for shake to undo.
- **Location**: set a position for Nearby jobs.
- **Camera**: the virtual scene camera works for the scanner.
- **Rotate** buttons in the side bar: landscape.
- Airplane mode (pull down the quick settings) to test offline behaviour.

## 2. Run with sample data (no accounts, works offline)

```bash
flutter pub get
flutter run --dart-define=USE_FAKES=true
```

`USE_FAKES` defaults to `true`. Everything runs in memory with clearly labeled sample data. The
login screen offers both sample accounts (a job seeker and an employer, Nova Tech HR).

In VS Code, `.vscode/launch.json` has the three run modes: **SAMPLE DATA**, **LOCAL EMULATORS** and
**LIVE**.

> Building for Android needs `android/app/google-services.json` (git-ignored). Get it once with
> `flutterfire configure` (section 4) or ask Lawk for the file. Sample mode does not use it at
> runtime, but the Gradle plugin needs it to build.

## 3. Run against the local Firebase Emulator Suite (no internet data)

```bash
firebase emulators:start            # Auth on 9099, Firestore on 8080, UI on http://localhost:4000
flutter run --dart-define=USE_FAKES=false --dart-define=USE_EMULATORS=true
```

The Android emulator reaches your PC at `10.0.2.2` (the default `EMULATOR_HOST`). On a physical
phone, use your PC's LAN address: `--dart-define=EMULATOR_HOST=192.168.x.x`. Debug builds allow
plain HTTP only to these emulator hosts; release builds are HTTPS-only. With emulators the AI uses
the offline sample engine (Firebase AI Logic has no emulator), labeled "Sample AI result".

Fill the emulator with data (section 6): sample jobs and the two demo accounts.

## 4. Run against the live Firebase project (`resumecraft-ai-d3239`, Spark plan)

The project is already set up by Lawk. A member who only runs the app needs steps 1, 2 and 7.

1. Ask Lawk to add your Google account to the Firebase project.
2. `firebase login`, then `flutterfire configure --project=resumecraft-ai-d3239 --platforms=android`.
   This writes `android/app/google-services.json` and refreshes `lib/firebase_options.dart`
   (public identifiers only; the API key is not a secret and App Check protects the quota).
3. (Owner, once) **Authentication > Email/Password** enabled; **Cloud Firestore** created.
4. (Owner, after rules change) `firebase deploy --only firestore:rules,firestore:indexes`.
5. (Owner, once) **App Check**: register the Android app with Play Integrity. For debug builds, run
   once, copy the debug token from `adb logcat | findstr DebugAppCheckProvider`, and add it under
   App Check > Apps > Manage debug tokens.
6. (Owner, once) **Firebase AI Logic**: choose the **Gemini Developer API** and enable it. The
   model name is `AppConfig.aiModel` (change with `--dart-define=AI_MODEL=...`). On the free tier
   inputs may be used to improve Google products: use made-up resumes for demos.
7. Run:

   ```bash
   flutter run --dart-define=USE_FAKES=false --dart-define=AI_MODEL=gemini-3.5-flash-lite
   ```

   Add `--dart-define=JOB_PROXY_URL=...` (section 5) and `--dart-define=PUSH_WORKER_URL=...`
   (section 7) when those are deployed. Without them the app uses the labeled sample jobs and skips
   push sending; everything else works the same.

Cloud Storage and Cloud Functions are not used (they need the paid Blaze plan): avatars are small
compressed images in the profile document, and push is sent by a Cloudflare Worker.

## 5. Job listings (Jooble proxy)

Real listings go through the Cloudflare Worker in `proxy/`, which keeps the Jooble key server-side.
See `proxy/README.md` for deploy steps. Then add
`--dart-define=JOB_PROXY_URL=https://<your-proxy>.workers.dev`.
Without `JOB_PROXY_URL` the app uses the labeled sample job database.

## 6. Seed data

See `scripts/README.md` for all options. In short:

```bash
npm --prefix scripts install
npm --prefix scripts run seed                     # 18 labeled sample jobs (emulator)
dart run scripts/export_demo_account.dart         # writes scripts/demo_account.json
node scripts/seed_demo.mjs                        # demo accounts (idempotent)
```

| Role | Email | Password |
|---|---|---|
| Job seeker Sara Ahmed (made up) | `sara.ahmed@example.com` | `Demo1234!` |
| Employer Omar Haddad, Nova Tech HR (made up) | `omar.haddad@example.com` | `Demo1234!` |

For the live project, set `GOOGLE_APPLICATION_CREDENTIALS` to a service-account file kept **outside
the repository** and `SEED_PROJECT_ID=resumecraft-ai-d3239`; for the emulators set
`FIRESTORE_EMULATOR_HOST=localhost:8080` and `FIREBASE_AUTH_EMULATOR_HOST=localhost:9099` instead.

## 7. Push notifications

### 7a. What the app does

After sign-in the app asks for notification permission (Android 13+), saves the device token in
`users/{uid}.fcmTokens` and removes it on sign-out. A message that arrives while the app is open
shows as a banner at the top; tapping a notification (or the banner) opens the chat or the
application it is about. Debug builds print the token in the log as `FCM device token: ...`.

### 7b. Test from the Firebase console (no Worker needed)

1. Run the app in LIVE mode on a phone or a Google Play emulator, sign in and allow notifications.
2. Copy the token from the debug console (`FCM device token: ...`), or from the user's document in
   Firestore (`fcmTokens`).
3. Firebase console > **Messaging** > **New campaign** > **Notifications**. Enter a title and text,
   then **Send test message**, paste the token, **Test**.
4. With the app in the background the notification appears in the system tray; with the app open
   it appears as the in-app banner.
5. To test opening a chat, add custom data under *Additional options*: `type` = `chat`,
   `conversationId` = an existing conversation id. For an application: `type` = `status`,
   `applicationId` = an existing application id.

### 7c. Deploy the push Worker (sends on new chat messages and status changes)

The Worker is in `backend/push-worker/` (TypeScript, Cloudflare free plan). Full details:
`backend/push-worker/README.md`.

```bash
cd backend/push-worker
npm install
npm test                                   # mocked Google APIs, no account needed
npx wrangler login
npx wrangler secret put GOOGLE_SERVICE_ACCOUNT   # paste the service-account JSON
npm run deploy                             # prints https://resumecraft-push.<you>.workers.dev
```

The service account JSON comes from Firebase console > Project settings > Service accounts >
Generate new private key. Paste it only into the secret prompt, then delete the downloaded file;
it must never be in the repository. Then run the app with
`--dart-define=PUSH_WORKER_URL=https://resumecraft-push.<you>.workers.dev`.

Check: sign in as Sara on one device and Omar on another (or the console test above for a single
device), send a chat message or change Sara's application status, and the other side gets a
notification.

## 8. Checks

```bash
flutter analyze
flutter test
npm --prefix test/firestore install      # once
npm --prefix test/firestore test         # Firestore rules tests (starts the emulator)
npm --prefix proxy test                  # job proxy
npm --prefix backend/push-worker test    # push Worker
flutter test integration_test -d emulator-5554   # both roles end to end, sample data
```

CI runs analyze, the Flutter tests, the proxy tests and the Worker tests and type check on every
pull request (`.github/workflows/ci.yml`). The rules tests and the integration test need the
Firebase emulator or a device, so run them locally before a pull request that changes rules or
navigation.

## 9. Secrets

Never commit API keys, service-account files, keystores, `key.properties`, `google-services.json`,
or `.env`/`.dev.vars` files. `.gitignore` already excludes them. The Jooble key and the Google
service account live only as Cloudflare Worker secrets.
