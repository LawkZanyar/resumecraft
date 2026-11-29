# Setup

## Run the app

| Mode | Command | VS Code (Run and Debug) |
|---|---|---|
| Sample data (default, no accounts) | `flutter run` | ResumeCraft SAMPLE DATA |
| Local Firebase emulators | `firebase emulators:start --only auth,firestore` then `flutter run --dart-define=USE_FAKES=false --dart-define=USE_EMULATORS=true` | ResumeCraft LOCAL EMULATORS |
| Live Firebase project | `flutter run --dart-define=USE_FAKES=false` | ResumeCraft LIVE |

In sample mode the login screen offers two made-up accounts: a **job seeker** (Sara Ahmed) and an
**employer** (Omar Haddad, Nova Tech HR). Both use the password `Sample1234`.

## Firebase project (Sprint 1)

The app uses the Firebase project in `lib/firebase_options.dart`. To connect your own copy:

1. Create a project on the free **Spark** plan at <https://console.firebase.google.com>.
2. **Authentication** > Sign-in method > enable **Email/Password**.
3. **Firestore Database** > Create database (production mode).
4. Install the tools once: `npm install -g firebase-tools` and `dart pub global activate flutterfire_cli`.
5. In the project folder: `firebase login`, then
   `flutterfire configure --project=<your-project-id> --platforms=android`.
   This rewrites `lib/firebase_options.dart` and creates `android/app/google-services.json`
   (that file is git-ignored; each teammate creates their own).
6. Deploy the security rules: `firebase deploy --only firestore:rules --project <your-project-id>`.

Roles: on the register screen every new account chooses **job seeker** or **employer**. The choice
is stored in `users/{uid}.role` and the security rules stop the app from changing it.

## Tests

```bash
flutter analyze
flutter test
npm --prefix test/firestore install   # once
npm --prefix test/firestore test      # security rules tests on the Firestore emulator
```

The rules tests need Java (Android Studio's JBR is enough when `JAVA_HOME` points to it).
