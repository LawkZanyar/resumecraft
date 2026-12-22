import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/theme/app_theme.dart';
import 'package:resumecraft/features/ai/data/ai_providers.dart';
import 'package:resumecraft/features/ai/data/checked_ai_service.dart';
import 'package:resumecraft/features/ai/data/fake_ai_service.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/home/presentation/views/home_screen.dart';
import 'package:resumecraft/features/resume/data/resume_providers.dart';
import 'package:resumecraft/features/resume/presentation/views/resume_list_screen.dart';
import 'package:resumecraft/shared/data/fakes/fake_profile_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_resume_repository.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

Future<ProviderContainer> pumpWith(
  WidgetTester tester,
  Widget screen, {
  Size size = const Size(400, 900),
  double textScale = 1,
  ThemeData? theme,
  bool consent = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final profiles = FakeProfileRepository();
  final base = await baseOverrides();
  final c = ProviderContainer(
    overrides: [
      ...base,
      resumeRepositoryProvider.overrideWithValue(FakeResumeRepository(latency: Duration.zero)),
      profileRepositoryProvider.overrideWithValue(profiles),
      aiServiceProvider.overrideWithValue(CheckedAiService(FakeAiService(latency: Duration.zero))),
    ],
    retry: (_, _) => null,
  );
  addTearDown(c.dispose);
  await signInSample(c);
  await profiles.saveProfile(
    UserProfile(
      userId: 'sample-user',
      fullName: 'Sara Ahmed',
      email: 'sample@resumecraft.app',
      createdAt: DateTime(2026),
      aiConsentAt: consent ? DateTime(2026) : null,
    ),
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
        child: MaterialApp(theme: theme ?? AppTheme.light, home: screen),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return c;
}

void main() {
  testWidgets('Home shows live score, activity and checklist tips', (tester) async {
    await pumpWith(tester, const HomeScreen());
    expect(
      find.text('Good morning, Sara').evaluate().isNotEmpty ||
          find.textContaining('Sara').evaluate().isNotEmpty,
      isTrue,
    );
    // The dashboard is long: scroll down to the activity list.
    await tester.scrollUntilVisible(
      find.textContaining('Edited "Product Designer (Sample)"'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Edited "Product Designer (Sample)"'), findsOneWidget);
    // No AI consent yet: tips come from the completion checklist. The latest
    // sample resume is complete, so the checklist has nothing to add.
    await tester.scrollUntilVisible(
      find.textContaining('covers all the essentials'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('covers all the essentials'), findsOneWidget);
  });

  testWidgets('Home uses AI recommendations after consent, labeled as sample', (tester) async {
    await pumpWith(tester, const HomeScreen(), consent: true);
    await tester.scrollUntilVisible(
      find.text('AI recommendations'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sample AI result'), findsWidgets);
    expect(find.text('Get AI recommendations'), findsNothing);
  });

  for (final (name, size, scale) in [
    ('small phone', const Size(320, 640), 1.0),
    ('large text', const Size(360, 740), 1.5),
  ]) {
    testWidgets('Home and My Resumes fit a $name', (tester) async {
      await pumpWith(tester, const HomeScreen(), size: size, textScale: scale);
      expect(tester.takeException(), isNull);
      await pumpWith(tester, const ResumeListScreen(), size: size, textScale: scale);
      expect(tester.takeException(), isNull);
      // Close the screens and let their sample-data delays finish.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  }

  testWidgets('dark mode renders Home without errors', (tester) async {
    await pumpWith(tester, const HomeScreen(), theme: AppTheme.dark);
    expect(tester.takeException(), isNull);
    expect(Theme.of(tester.element(find.byType(HomeScreen))).brightness, Brightness.dark);
  });
}
