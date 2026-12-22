# Release guide (`v1.0.0`)

## 1. Create the signing key (once, by the release owner)

```bash
keytool -genkey -v -keystore %USERPROFILE%\resumecraft-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias resumecraft
```

Keep the `.jks` file and its passwords outside the repository (for example in a password manager).

## 2. Point the build at it

Create `android/key.properties` (already git-ignored):

```properties
storePassword=<store password>
keyPassword=<key password>
keyAlias=resumecraft
storeFile=C:/Users/<you>/resumecraft-release.jks
```

Use forward slashes in `storeFile`: this is a Java properties file, where a single backslash is an
escape character.

Release builds shrink the code with R8. `android/app/proguard-rules.pro` already tells R8 that the
optional non-Latin ML Kit recognizers are not bundled (the app reads English only).

Without this file, `flutter build apk --release` still works but is signed with the debug key,
which is fine for testing and not for distribution.

## 3. Build

```bash
flutter clean
flutter pub get
flutter analyze
flutter test
flutter build apk --release --dart-define=USE_FAKES=false
```

Add `--dart-define=JOB_PROXY_URL=https://...` when the job proxy is deployed and
`--dart-define=PUSH_WORKER_URL=https://...` when the push Worker is deployed
(`backend/push-worker/README.md`). Release builds use App Check with Play Integrity, so register
the release key's SHA-256 fingerprint in the Firebase console (Project settings > Your apps > Add
fingerprint). The APK is at `build/app/outputs/flutter-apk/app-release.apk`.

Push notifications in a release build need nothing extra in the app: `google-services.json` and
the notification icon are already configured. Check once on a real phone that a message from the
Firebase console arrives (see `docs/setup.md`, section 7b).

For a demo without accounts, build with `--dart-define=USE_FAKES=true` instead.

## 4. Publish the GitHub release

1. Merge `develop` into `main` and tag it: `git tag v1.0.0 && git push origin v1.0.0`.
2. On GitHub: **Releases → Draft a new release**, choose `v1.0.0`, paste the highlights from
   `docs/sprint-reports/sprint-4.md`, and attach `app-release.apk`.

## 5. Before tagging

- Run the integration tests on a phone or emulator: `flutter test integration_test -d <device>`.
- Check both roles on at least two Android phones if available (one as Sara, one as Omar), with
  push between them.
- Check `docs/security-review.md` is still accurate and the rules are deployed
  (`firebase deploy --only firestore:rules,firestore:indexes`).
- Confirm no "Available in Sprint N" labels remain: outside `lib/core/widgets/sprint_label.dart`
  nothing may use `SprintLabel`, `SprintLockedTile`, `SprintLockedButton` or `SprintPlaceholderScreen`.
