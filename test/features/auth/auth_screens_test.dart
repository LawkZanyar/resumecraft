import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/app.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/auth/presentation/views/login_screen.dart';
import 'package:resumecraft/features/auth/presentation/views/register_screen.dart';
import 'package:resumecraft/shared/data/fakes/fake_auth_repository.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

Future<void> _enter(WidgetTester tester, Finder field, String text) async {
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
}

Finder _inner(String key) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextFormField));

void main() {
  testWidgets('login shows validation errors for empty fields', (tester) async {
    await pumpScreen(tester, const LoginScreen());
    await tester.tap(find.byKey(const Key('login_submit')));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });

  testWidgets('register validates the role, password rules and matching', (tester) async {
    await pumpScreen(tester, const RegisterScreen());
    await _enter(tester, find.byKey(const Key('register_name')), 'Test User');
    await _enter(tester, find.byKey(const Key('register_email')), 'test@example.com');
    await _enter(tester, _inner('register_password'), 'short');
    await tester.ensureVisible(find.byKey(const Key('register_submit')));
    await tester.tap(find.byKey(const Key('register_submit')));
    await tester.pump();
    expect(find.text('Use at least 8 characters'), findsOneWidget);
    expect(find.text('Choose job seeker or employer.'), findsOneWidget);
  });

  testWidgets('registering as an employer stores the role and opens the dashboard', (tester) async {
    final overrides = await baseOverrides(prefs: {'onboarding_seen': true});
    final container = ProviderContainer(overrides: overrides, retry: (_, _) => null);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ResumeCraftApp()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('go_register')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('role_employer')));
    await _enter(tester, find.byKey(const Key('register_name')), 'Rana Aziz');
    await _enter(tester, find.byKey(const Key('register_email')), 'rana@example.com');
    await _enter(tester, _inner('register_password'), 'Password1');
    await _enter(tester, _inner('register_confirm'), 'Password1');
    await tester.ensureVisible(find.byKey(const Key('register_submit')));
    await tester.tap(find.byKey(const Key('register_submit')));
    await tester.pumpAndSettle();
    expect(container.read(currentProfileProvider).value?.role, UserRole.employer);
    // The employer shell: its own tabs, no seeker tabs.
    final bar = find.byType(NavigationBar);
    expect(find.descendant(of: bar, matching: find.text('My Jobs')), findsOneWidget);
    expect(find.descendant(of: bar, matching: find.text('Resumes')), findsNothing);
  });

  testWidgets('first launch shows onboarding, then login, then the seeker home', (tester) async {
    final overrides = await baseOverrides();
    await tester.pumpWidget(ProviderScope(overrides: overrides, child: const ResumeCraftApp()));
    await tester.pumpAndSettle();
    expect(find.text('Build a standout resume'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sample_seeker')));
    await tester.tap(find.byKey(const Key('login_submit')));
    await tester.pumpAndSettle();
    expect(find.text('Quick actions'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('every seeker tab is reachable from the bottom bar', (tester) async {
    final overrides = await baseOverrides(prefs: {'onboarding_seen': true});
    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    await signInSample(container);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ResumeCraftApp()),
    );
    await tester.pumpAndSettle();
    expect(container.read(currentUserProvider), isNotNull);
    for (final label in ['Resumes', 'Assistant', 'Jobs', 'Profile', 'Home']) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
      await tester.pumpAndSettle();
    }
    expect(find.text('Quick actions'), findsOneWidget);
  });

  testWidgets('the sample employer gets the employer shell and every tab works', (tester) async {
    final overrides = await baseOverrides(prefs: {'onboarding_seen': true});
    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    await container
        .read(authRepositoryProvider)
        .signIn(
          email: FakeAuthRepository.sampleEmployerEmail,
          password: FakeAuthRepository.samplePassword,
        );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ResumeCraftApp()),
    );
    await tester.pumpAndSettle();
    final bar = find.byType(NavigationBar);
    expect(find.descendant(of: bar, matching: find.text('Dashboard')), findsOneWidget);
    expect(find.descendant(of: bar, matching: find.text('Resumes')), findsNothing);
    for (final label in ['My Jobs', 'Applicants', 'Messages', 'Profile', 'Dashboard']) {
      await tester.tap(find.descendant(of: bar, matching: find.text(label)));
      await tester.pumpAndSettle();
    }
    expect(find.descendant(of: bar, matching: find.text('Dashboard')), findsOneWidget);
  });
}
