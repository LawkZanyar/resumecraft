import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/router.dart';
import 'package:resumecraft/app/routes.dart';
import 'package:resumecraft/app/theme/theme_mode_controller.dart';

import '../helpers/landscape.dart';

/// Android accessibility guidelines on the main screens of both roles, in
/// light and dark mode: tap targets of at least 48x48, labels on every
/// tappable control, and readable text contrast.
void main() {
  const seekerScreens = [
    Routes.home,
    Routes.resumes,
    Routes.assistant,
    Routes.jobs,
    Routes.recommendedJobs,
    Routes.tracker,
    Routes.trackerStats,
    Routes.profile,
  ];
  const employerScreens = [
    Routes.dashboard,
    Routes.myJobs,
    Routes.applicants,
    Routes.messages,
    Routes.employerAnalytics,
  ];

  Future<void> check(WidgetTester tester, ProviderContainer c, String route) async {
    c.read(routerProvider).go(route);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline), reason: route);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: route);
    await expectLater(tester, meetsGuideline(textContrastGuideline), reason: route);
  }

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('job seeker screens meet the guidelines ($mode)', (tester) async {
      final handle = tester.ensureSemantics();
      final c = await pumpSignedInApp(tester);
      if (dark) {
        await c.read(themeModeProvider.notifier).setMode(ThemeMode.dark);
      }
      for (final r in seekerScreens) {
        await check(tester, c, r);
      }
      handle.dispose();
    });

    testWidgets('employer screens meet the guidelines ($mode)', (tester) async {
      final handle = tester.ensureSemantics();
      final c = await pumpSignedInApp(tester, employer: true);
      if (dark) {
        await c.read(themeModeProvider.notifier).setMode(ThemeMode.dark);
      }
      for (final r in employerScreens) {
        await check(tester, c, r);
      }
      handle.dispose();
    });
  }

  testWidgets('large text (2x) does not overflow the main screens of both roles', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final c = await pumpSignedInApp(tester);
    for (final r in [Routes.home, Routes.resumes, Routes.jobs, Routes.tracker, Routes.profile]) {
      await expectFitsAt(tester, c, r);
    }
    final e = await pumpSignedInApp(tester, employer: true);
    for (final r in [Routes.dashboard, Routes.myJobs, Routes.applicants, Routes.messages]) {
      await expectFitsAt(tester, e, r);
    }
    // Let sample-data delays of the first app finish.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
