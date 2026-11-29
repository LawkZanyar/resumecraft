import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/router.dart';
import 'package:resumecraft/app/routes.dart';
import 'package:resumecraft/features/auth/data/firebase_auth_repository.dart';
import 'package:resumecraft/features/auth/data/firestore_profile_repository.dart';
import 'package:resumecraft/shared/domain/domain.dart';

void main() {
  group('route protection', () {
    test('signed-out users are sent to login from private screens', () {
      expect(authRedirect(signedIn: false, location: Routes.home), Routes.login);
      expect(authRedirect(signedIn: false, location: Routes.resumes), Routes.login);
      expect(authRedirect(signedIn: false, location: Routes.register), isNull);
      expect(authRedirect(signedIn: false, location: Routes.splash), isNull);
    });
    test('signed-in users skip the access screens and land on their role home', () {
      expect(
        authRedirect(signedIn: true, location: Routes.login, role: UserRole.seeker),
        Routes.home,
      );
      expect(
        authRedirect(signedIn: true, location: Routes.login, role: UserRole.employer),
        Routes.dashboard,
      );
      expect(authRedirect(signedIn: true, location: Routes.jobs, role: UserRole.seeker), isNull);
    });
    test('the router waits while the role is unknown', () {
      expect(authRedirect(signedIn: true, location: Routes.login), isNull);
      expect(authRedirect(signedIn: true, location: Routes.myJobs), isNull);
    });
    test('each role is kept out of the other role areas', () {
      expect(
        authRedirect(signedIn: true, location: Routes.myJobs, role: UserRole.seeker),
        Routes.home,
      );
      expect(
        authRedirect(signedIn: true, location: Routes.resumeEdit('r1'), role: UserRole.employer),
        Routes.dashboard,
      );
      expect(
        authRedirect(signedIn: true, location: Routes.editProfile, role: UserRole.employer),
        isNull,
      );
      expect(
        authRedirect(signedIn: true, location: Routes.chat('c1'), role: UserRole.seeker),
        isNull,
      );
    });
  });

  group('FirebaseAuthRepository', () {
    test('register, sign out and sign in again', () async {
      final repo = FirebaseAuthRepository(MockFirebaseAuth());
      final r = await repo.register(
        fullName: 'Test User',
        email: 'test@example.com',
        password: 'Password1',
      );
      expect(r.isOk, isTrue);
      expect(repo.currentUser, isNotNull);
      await repo.signOut();
      expect(repo.currentUser, isNull);
      final s = await repo.signIn(email: 'test@example.com', password: 'Password1');
      expect(s.isOk, isTrue);
    });

    test('maps Firebase error codes to friendly failures', () {
      Failure m(String code) => FirebaseAuthRepository.mapError(FirebaseAuthException(code: code));
      expect(m('invalid-credential').message, 'Incorrect email or password.');
      expect(m('email-already-in-use').kind, FailureKind.auth);
      expect(m('network-request-failed').kind, FailureKind.offline);
      expect(m('weak-password').kind, FailureKind.validation);
    });
  });

  group('FirestoreProfileRepository', () {
    test('saves, watches and deletes the users document', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreProfileRepository(db);
      final p = UserProfile(
        userId: 'u1',
        fullName: 'Sara',
        email: 's@example.com',
        createdAt: DateTime(2026),
      );
      await repo.saveProfile(p);
      expect((await repo.watchProfile('u1').first)?.fullName, 'Sara');
      await db.collection('users').doc('u1').collection('savedJobs').doc('j').set({'jobId': 'j'});
      await repo.deleteProfile('u1');
      expect(await repo.watchProfile('u1').first, isNull);
      expect((await db.collection('users').doc('u1').collection('savedJobs').get()).docs, isEmpty);
    });
  });
}
