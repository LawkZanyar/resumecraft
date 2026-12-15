import 'package:local_auth/local_auth.dart';

/// What the device can do for unlocking the vault.
enum UnlockCapability {
  /// Fingerprint or face is enrolled.
  biometrics,

  /// No biometrics, but a screen lock (PIN, pattern, password) is set.
  deviceCredential,

  /// No secure lock at all: the app's own vault PIN is used instead.
  none,
}

enum UnlockResult { success, cancelled, lockedOut, unavailable, failed }

abstract interface class BiometricService {
  Future<UnlockCapability> capability();

  /// Shows the system prompt. Device PIN/pattern is allowed as a fallback.
  Future<UnlockResult> authenticate(String reason);
}

class DeviceBiometricService implements BiometricService {
  DeviceBiometricService([LocalAuthentication? auth]) : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<UnlockCapability> capability() async {
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) return UnlockCapability.none;
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isNotEmpty ? UnlockCapability.biometrics : UnlockCapability.deviceCredential;
    } on Exception {
      return UnlockCapability.none;
    }
  }

  @override
  Future<UnlockResult> authenticate(String reason) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
      return ok ? UnlockResult.success : UnlockResult.failed;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.userRequestedFallback => UnlockResult.cancelled,
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout => UnlockResult.lockedOut,
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.noBiometricHardware ||
        LocalAuthExceptionCode.noBiometricsEnrolled => UnlockResult.unavailable,
        _ => UnlockResult.failed,
      };
    } on Exception {
      return UnlockResult.failed;
    }
  }
}
