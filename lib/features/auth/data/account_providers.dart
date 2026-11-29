import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../shared/data/fakes/fake_auth_repository.dart';
import '../../../shared/data/fakes/fake_profile_repository.dart';
import '../../../shared/domain/domain.dart';
import 'firebase_auth_repository.dart';
import 'firestore_profile_repository.dart';

/// Model layer for accounts: the session, the user's profile document and
/// the role. ViewModels read these; Views never call the repositories.

/// In-memory fake when `USE_FAKES=true`, Firebase Auth otherwise.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) =>
      AppConfig.useFakes ? FakeAuthRepository() : FirebaseAuthRepository(FirebaseAuth.instance),
);

/// `users/{uid}` documents.
final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => AppConfig.useFakes
      ? FakeProfileRepository()
      : FirestoreProfileRepository(FirebaseFirestore.instance),
);

final authStateProvider = StreamProvider<AuthUser?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

/// The signed-in user, or null while signed out or still loading.
final currentUserProvider = Provider<AuthUser?>((ref) => ref.watch(authStateProvider).value);

/// The signed-in user id, or null.
final currentUserIdProvider = Provider<String?>((ref) => ref.watch(currentUserProvider)?.uid);

/// Profile of the signed-in user; null while signed out. Accounts created
/// before roles existed have no document yet and are treated as job seekers.
final currentProfileProvider = StreamProvider<UserProfile?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return Stream.value(null);
  return ref
      .watch(profileRepositoryProvider)
      .watchProfile(user.uid)
      .map(
        (p) =>
            p ??
            UserProfile(
              userId: user.uid,
              fullName: user.displayName ?? '',
              email: user.email,
              createdAt: DateTime.now(),
            ),
      );
});

/// True while a new account is being created and its profile (with the
/// chosen role) is not written yet. The router waits instead of guessing.
class RegistrationInProgress extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final registrationInProgressProvider = NotifierProvider<RegistrationInProgress, bool>(
  RegistrationInProgress.new,
);

/// The signed-in user's role, or null while signed out or still loading.
final currentRoleProvider = Provider<UserRole?>((ref) {
  if (ref.watch(registrationInProgressProvider)) return null;
  if (ref.watch(currentUserProvider) == null) return null;
  return ref.watch(currentProfileProvider).value?.role;
});
