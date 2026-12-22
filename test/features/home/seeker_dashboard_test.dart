import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/features/home/presentation/views/home_screen.dart';
import 'package:resumecraft/features/onboarding/presentation/views/onboarding_screen.dart';

import '../../helpers/test_app.dart';

/// Drags the dashboard up until [f] is on screen and can be tapped.
Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  final list = find.byType(Scrollable).first;
  for (var i = 0; i < 30 && f.hitTestable().evaluate().isEmpty; i++) {
    await tester.drag(list, const Offset(0, -250));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('seeker Home shows recent applications and jobs recommended for the resume', (tester) async {
    final c = await pumpScreen(tester, const HomeScreen());
    await signInSample(c);
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.byKey(const Key('home_messages')));
    expect(find.byKey(const Key('home_messages')), findsOneWidget);
    await _scrollTo(tester, find.text('Recent applications'));
    expect(find.text('Recent applications'), findsOneWidget);
    // The sample job seeker has applied to the sample employer in the app.
    // Jobs ranked against the latest resume's skills, with the match %.
    await _scrollTo(tester, find.text('Recommended for you'));
    await _scrollTo(tester, find.textContaining('% match').first);
    expect(find.textContaining('% match'), findsWidgets);
  });

  testWidgets('onboarding ends with the two roles', (tester) async {
    await pumpScreen(tester, const OnboardingScreen());
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('For job seekers and employers'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
  });
}
