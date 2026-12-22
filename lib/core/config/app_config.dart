/// Compile-time configuration for ResumeCraft AI.
///
/// Values come from `--dart-define` so that no secret is ever committed.
/// Example: `flutter run --dart-define=USE_FAKES=false`.
abstract final class AppConfig {
  static const String appName = 'ResumeCraft AI';

  /// The single switch between the two run modes:
  /// - true: in-memory fakes and labeled sample data, no accounts needed.
  /// - false: Firebase Auth, Cloud Firestore, Firebase AI Logic and the job proxy.
  static const bool useFakes = bool.fromEnvironment('USE_FAKES', defaultValue: true);

  /// Host of the Firebase Emulator Suite, used when the Firebase project id
  /// starts with `demo-`. 10.0.2.2 is the host machine from the Android emulator.
  static const String emulatorHost = String.fromEnvironment(
    'EMULATOR_HOST',
    defaultValue: '10.0.2.2',
  );

  /// Connect Auth and Firestore to the local Firebase Emulator Suite even when
  /// `firebase_options.dart` belongs to a real project. Projects whose id
  /// starts with `demo-` always use the emulators.
  static const bool useEmulators = bool.fromEnvironment('USE_EMULATORS');

  /// Cloudflare Worker that sends push notifications (Sprint 4).
  /// Empty means "no push trigger": chat and status changes still work.
  static const String pushWorkerUrl = String.fromEnvironment('PUSH_WORKER_URL');

  /// Base URL of the job API proxy (holds the Jooble key server-side).
  /// Empty means "no live job source": the labeled sample database is used.
  static const String jobProxyUrl = String.fromEnvironment('JOB_PROXY_URL');

  /// Gemini model used through Firebase AI Logic. Kept in one place so it can
  /// be updated when Google retires a model.
  static const String aiModel = String.fromEnvironment(
    'AI_MODEL',
    defaultValue: 'gemini-2.5-flash',
  );

  /// Seconds before an AI request is abandoned with a timeout message.
  static const int aiTimeoutSeconds = 30;
}
