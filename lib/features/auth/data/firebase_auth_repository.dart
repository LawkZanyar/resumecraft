import 'package:firebase_auth/firebase_auth.dart';

import '../../../shared/domain/domain.dart';

/// Email-and-password authentication with Firebase Auth. Firebase keeps the
/// session on the device, so users stay signed in across restarts.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth);

  final FirebaseAuth _auth;

  static AuthUser? _map(User? u) =>
      u == null ? null : AuthUser(uid: u.uid, email: u.email ?? '', displayName: u.displayName);

  /// Turns Firebase error codes into messages a user can act on.
  static Failure mapError(Object e) {
    if (e is! FirebaseAuthException) {
      return Failure(FailureKind.unknown, 'Something went wrong. Please try again.', cause: e);
    }
    return switch (e.code) {
      'invalid-email' => const Failure.validation('That email address is not valid.'),
      'user-disabled' => const Failure.auth('This account has been disabled.'),
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => const Failure.auth('Incorrect email or password.'),
      'email-already-in-use' => const Failure.auth('An account already exists for that email.'),
      'weak-password' => const Failure.validation('Choose a stronger password.'),
      'too-many-requests' => const Failure.auth('Too many attempts. Wait a moment and try again.'),
      'network-request-failed' => const Failure.offline(),
      'requires-recent-login' => const Failure.auth(
        'Please confirm your password again to continue.',
      ),
      _ => Failure(FailureKind.auth, 'Sign-in failed (${e.code}).', cause: e),
    };
  }

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Stream<AuthUser?> authStateChanges() =>
      // userChanges also fires when the display name is set after sign-up.
      _auth.userChanges().map(_map);

  @override
  Future<Result<AuthUser>> signIn({required String email, required String password}) =>
      guard(() async {
        final c = await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
        return _map(c.user)!;
      }, onError: mapError);

  @override
  Future<Result<AuthUser>> register({
    required String fullName,
    required String email,
    required String password,
  }) => guard(() async {
    final c = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
    await c.user!.updateDisplayName(fullName.trim());
    return AuthUser(
      uid: c.user!.uid,
      email: c.user!.email ?? email.trim(),
      displayName: fullName.trim(),
    );
  }, onError: mapError);

  @override
  Future<Result<void>> sendPasswordReset(String email) => guard(() async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Do not reveal whether an account exists.
      if (e.code != 'user-not-found') rethrow;
    }
  }, onError: mapError);

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<String?> idToken() async => _auth.currentUser?.getIdToken();

  @override
  Future<Result<void>> reauthenticate(String password) => guard(() async {
    final u = _auth.currentUser;
    if (u == null || u.email == null) throw const Failure.auth('Not signed in.');
    await u.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: u.email!, password: password),
    );
  }, onError: mapError);

  @override
  Future<Result<void>> deleteAccount() => guard(() async {
    final u = _auth.currentUser;
    if (u == null) throw const Failure.auth('Not signed in.');
    await u.delete();
  }, onError: mapError);
}
