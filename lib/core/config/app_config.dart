/// Compile-time configuration for ResumeCraft AI.
///
/// Values come from `--dart-define` so that no secret is ever committed.
/// Example: `flutter run --dart-define=USE_FAKES=false`.
abstract final class AppConfig {
  static const String appName = 'ResumeCraft AI';

  /// The single switch between the two run modes:
  /// - true: in-memory fakes and labeled sample data, no accounts needed.
  /// - false: Firebase Auth and Cloud Firestore (more services in later sprints).
  static const bool useFakes = bool.fromEnvironment('USE_FAKES', defaultValue: true);

  /// Host of the Firebase Emulator Suite. 10.0.2.2 is the host machine from
  /// the Android emulator.
  static const String emulatorHost = String.fromEnvironment(
    'EMULATOR_HOST',
    defaultValue: '10.0.2.2',
  );

  /// Connect Auth and Firestore to the local Firebase Emulator Suite even when
  /// `firebase_options.dart` belongs to a real project. Projects whose id
  /// starts with `demo-` always use the emulators.
  static const bool useEmulators = bool.fromEnvironment('USE_EMULATORS');
}
