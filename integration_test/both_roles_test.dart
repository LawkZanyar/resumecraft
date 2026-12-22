// Main journeys of both roles on a device or emulator (Task 4.8), with sample
// data (USE_FAKES=true, the default):
//   employer: register, post a job with required skills
//   job seeker: register, build a resume, analyze it, apply to the job, chat
//   employer: see the applicant, change the status, reply in the chat
//
// Run: flutter test integration_test/both_roles_test.dart -d <device-id>
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:resumecraft/app/app.dart';
import 'package:resumecraft/core/providers/core_providers.dart';
import 'package:resumecraft/features/notifications/data/notification_providers.dart';
import 'package:resumecraft/features/notifications/data/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t) => t.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 15),
  );

  Future<void> tap(WidgetTester t, Finder f) async {
    // Middle of the screen, so nothing (like the bottom bar) covers it.
    final e = t.element(f.first);
    if (Scrollable.maybeOf(e) != null) {
      await Scrollable.ensureVisible(e, alignment: 0.5);
    }
    await t.pumpAndSettle();
    await t.tap(f.first);
    await settle(t);
  }

  Future<void> tapKey(WidgetTester t, String key) => tap(t, find.byKey(Key(key)));
  Future<void> tapText(WidgetTester t, String text) => tap(t, find.text(text));

  Future<void> enter(WidgetTester t, String key, String value) async {
    final inner = find.descendant(of: find.byKey(Key(key)), matching: find.byType(EditableText));
    final target = inner.evaluate().isNotEmpty ? inner.first : find.byKey(Key(key)).first;
    await t.ensureVisible(target);
    await t.enterText(target, value);
    await t.pump();
  }

  Future<void> register(WidgetTester t, {required String role, required String email}) async {
    await tapKey(t, 'go_register');
    await tapKey(t, 'role_$role');
    await enter(t, 'register_name', role == 'employer' ? 'Omar Test' : 'Sara Test');
    await enter(t, 'register_email', email);
    await enter(t, 'register_password', 'Password123');
    await enter(t, 'register_confirm', 'Password123');
    FocusManager.instance.primaryFocus?.unfocus();
    await tapKey(t, 'register_submit');
  }

  Future<void> signOut(WidgetTester t) async {
    // Let snack bars (for example "Job posted") close so they cover nothing.
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    await tapText(t, 'Profile');
    await tapKey(t, 'sign_out');
    final confirm = find.widgetWithText(FilledButton, 'Sign out');
    if (confirm.evaluate().isNotEmpty) await tap(t, confirm);
    await settle(t);
  }

  testWidgets('employer posts, job seeker applies and chats, employer answers', (t) async {
    SharedPreferences.setMockInitialValues({'onboarding_seen': true});
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          notificationServiceProvider.overrideWithValue(RecordingNotificationService()),
        ],
        child: const ResumeCraftApp(),
      ),
    );
    await settle(t);

    // ---- Employer: register and post a job --------------------------------
    await register(t, role: 'employer', email: 'omar.test@example.com');
    expect(find.text('Dashboard'), findsWidgets);
    await tapText(t, 'My Jobs');
    await tapKey(t, 'post_new_job');
    await enter(t, 'post_title', 'Integration Flutter Developer');
    await enter(t, 'post_location', 'Erbil, Iraq');
    await enter(t, 'post_description', 'Build mobile features with Flutter. Sample post.');
    for (final skill in ['Flutter', 'Dart']) {
      await enter(t, 'post_required', skill);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pump();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await tapKey(t, 'post_save');
    expect(find.text('Integration Flutter Developer'), findsWidgets);
    await signOut(t);

    await register(t, role: 'seeker', email: 'sara.test@example.com');
    expect(find.text('Quick actions'), findsOneWidget);
    await tapText(t, 'Create resume');
    await enter(t, 'field_title', 'Flutter CV');
    await tapKey(t, 'editor_save');
    await t.pageBack();
    await settle(t);

    await tapText(t, 'Assistant');
    await tapText(t, 'Resume analysis');
    await tapKey(t, 'analyze_button');
    if (find.byKey(const Key('ai_consent_agree')).evaluate().isNotEmpty) {
      await tapKey(t, 'ai_consent_agree');
    }
    expect(find.byKey(const Key('analysis_score')), findsOneWidget);
    await t.pageBack();
    await settle(t);

    await tapText(t, 'Jobs');
    await tapText(t, 'Integration Flutter Developer');
    await tapKey(t, 'apply_in_app');
    await tapKey(t, 'apply_send');
    expect(find.textContaining('Applied'), findsWidgets);
    await tapKey(t, 'start_chat');
    await enter(t, 'chat_input', 'Hello, I just applied.');
    await tapKey(t, 'chat_send');
    expect(find.text('Hello, I just applied.'), findsOneWidget);
    await t.pageBack();
    await settle(t);
    await t.pageBack();
    await settle(t);
    await signOut(t);

    await enter(t, 'login_email', 'omar.test@example.com');
    await enter(t, 'login_password', 'Password123');
    FocusManager.instance.primaryFocus?.unfocus();
    await tapKey(t, 'login_submit');
    await tapText(t, 'Applicants');
    await tapText(t, 'Sara Test');
    await tapKey(t, 'status_interviewScheduled');
    await tapKey(t, 'applicant_save');
    expect(find.textContaining('The applicant sees the new status'), findsOneWidget);
    await tapKey(t, 'start_chat');
    expect(find.text('Hello, I just applied.'), findsOneWidget);
    await enter(t, 'chat_input', 'Thanks! Can you come on Monday?');
    await tapKey(t, 'chat_send');
    expect(find.text('Thanks! Can you come on Monday?'), findsOneWidget);
  });
}
