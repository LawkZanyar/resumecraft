import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/app.dart';
import 'package:resumecraft/app/router.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/shared/data/fakes/fake_auth_repository.dart';

import 'test_app.dart';

/// A landscape phone: 2400 x 1080 pixels at 3x = 800 x 360 logical pixels.
void setLandscapePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(2400, 1080);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Starts the whole app (sample data) signed in as the sample job seeker, or
/// the sample employer with [employer].
Future<ProviderContainer> pumpSignedInApp(
  WidgetTester tester, {
  bool employer = false,
  List<Override> overrides = const [],
}) async {
  final c = ProviderContainer(
    overrides: [
      ...await baseOverrides(prefs: {'onboarding_seen': true}),
      ...overrides,
    ],
    retry: (_, _) => null,
  );
  addTearDown(c.dispose);
  await c
      .read(authRepositoryProvider)
      .signIn(
        email: employer ? FakeAuthRepository.sampleEmployerEmail : FakeAuthRepository.sampleEmail,
        password: FakeAuthRepository.samplePassword,
      );
  await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const ResumeCraftApp()));
  await tester.pumpAndSettle();
  return c;
}

/// Opens [location] in the running app and fails the test on any layout
/// error (for example an overflow) while it is shown.
Future<void> expectFitsAt(WidgetTester tester, ProviderContainer c, String location) async {
  c.read(routerProvider).go(location);
  await tester.pumpAndSettle();
  // Let sample-data delays finish so no timer outlives the test.
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
  final error = tester.takeException();
  expect(error, isNull, reason: 'layout problem on $location: $error');
}
