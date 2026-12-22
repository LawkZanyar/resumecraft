import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/app.dart';
import 'package:resumecraft/app/router.dart';
import 'package:resumecraft/app/routes.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/shared/data/fakes/fake_auth_repository.dart';

import '../helpers/test_app.dart';

void main() {
  testWidgets('employer, then job seeker, then the employer again on one phone', (tester) async {
    final c = ProviderContainer(
      overrides: [
        ...await baseOverrides(prefs: {'onboarding_seen': true}),
      ],
      retry: (_, _) => null,
    );
    addTearDown(c.dispose);
    final auth = c.read(authRepositoryProvider);
    Future<void> signIn(String email) async {
      await auth.signIn(email: email, password: FakeAuthRepository.samplePassword);
      await tester.pumpAndSettle();
    }

    Future<void> signOut() async {
      await auth.signOut();
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const ResumeCraftApp()));
    await tester.pumpAndSettle();
    await signIn(FakeAuthRepository.sampleEmployerEmail);
    for (final r in [Routes.employerAnalytics, Routes.myJobs, Routes.applicants]) {
      c.read(routerProvider).go(r);
      await tester.pumpAndSettle();
    }
    await signOut();
    await signIn(FakeAuthRepository.sampleEmail);
    expect(find.text('Quick actions'), findsOneWidget);
    await signOut();
    await signIn(FakeAuthRepository.sampleEmployerEmail);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Open jobs'), findsOneWidget);
  });
}
