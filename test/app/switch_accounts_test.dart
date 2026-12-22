import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/app.dart';
import 'package:resumecraft/app/router.dart';
import 'package:resumecraft/app/routes.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/shared/data/fakes/fake_auth_repository.dart';

import '../helpers/test_app.dart';

/// Signing out and in as another account on one phone, visiting the main
/// screens of each role, must never rebuild providers in the middle of a
/// build (Riverpod's "setState() or markNeedsBuild() called during build").
void main() {
  const seekerScreens = [
    Routes.home,
    Routes.resumes,
    Routes.assistant,
    Routes.jobs,
    Routes.tracker,
    Routes.trackerStats,
    Routes.recommendedJobs,
    Routes.inbox,
    Routes.interview,
    Routes.profile,
  ];
  const employerScreens = [
    Routes.dashboard,
    Routes.employerAnalytics,
    Routes.myJobs,
    Routes.applicants,
    Routes.messages,
    Routes.profile,
  ];

  for (final firstEmployer in [true, false]) {
    final order = firstEmployer ? 'employer first' : 'job seeker first';
    testWidgets('switching accounts on one phone ($order)', (tester) async {
      final c = ProviderContainer(
        overrides: [
          ...await baseOverrides(prefs: {'onboarding_seen': true}),
        ],
        retry: (_, _) => null,
      );
      addTearDown(c.dispose);
      final auth = c.read(authRepositoryProvider);
      Future<void> session(bool employer) async {
        await auth.signIn(
          email: employer ? FakeAuthRepository.sampleEmployerEmail : FakeAuthRepository.sampleEmail,
          password: FakeAuthRepository.samplePassword,
        );
        await tester.pumpAndSettle();
        for (final r in employer ? employerScreens : seekerScreens) {
          c.read(routerProvider).go(r);
          await tester.pumpAndSettle();
          await tester.pump(const Duration(seconds: 2));
          expect(tester.takeException(), isNull, reason: r);
        }
        await auth.signOut();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'sign-out');
      }

      await tester.pumpWidget(
        UncontrolledProviderScope(container: c, child: const ResumeCraftApp()),
      );
      await tester.pumpAndSettle();
      for (final employer in [firstEmployer, !firstEmployer, firstEmployer, !firstEmployer]) {
        await session(employer);
      }
      await tester.pump(const Duration(seconds: 2));
    });
  }
}
