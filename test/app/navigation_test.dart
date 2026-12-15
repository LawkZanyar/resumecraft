import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/app.dart';
import 'package:resumecraft/app/router.dart';
import 'package:resumecraft/app/routes.dart';

import '../helpers/test_app.dart';

void main() {
  // Regression: pushing a page inside a tab while a full-screen page (chat)
  // is on top broke the navigator. Cross-area links use `go`.
  testWidgets('going from the chat to an application inside the Jobs tab', (tester) async {
    final c = ProviderContainer(overrides: await baseOverrides(prefs: {'onboarding_seen': true}));
    addTearDown(c.dispose);
    await signInSample(c);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const ResumeCraftApp()));
    await tester.pumpAndSettle();
    final router = c.read(routerProvider);
    router.go(Routes.jobs);
    await tester.pumpAndSettle();
    router.push(Routes.jobDetails('nova-04')).ignore();
    await tester.pumpAndSettle();
    router.push(Routes.chat('nova-02_sample-user')).ignore();
    await tester.pumpAndSettle();
    router.go(Routes.applicationDetails('sample-inapp-sara-1'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Application'), findsOneWidget);
  });
}
