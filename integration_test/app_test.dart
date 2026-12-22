// Main job seeker journey on a device or emulator (Task 4.8), in sample-data
// mode: register -> build a resume -> analyze it -> search jobs -> check
// compatibility -> add to the tracker -> set a reminder. Both roles together
// are in both_roles_test.dart.
//
// Run: flutter test integration_test -d <device-id>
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

  Future<void> settle(WidgetTester t, [int seconds = 3]) async {
    await t.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      Duration(seconds: seconds + 10),
    );
  }

  Future<void> tapKey(WidgetTester t, String key) async {
    final f = find.byKey(Key(key));
    await t.ensureVisible(f.first);
    await t.pumpAndSettle();
    await t.tap(f.first);
    await settle(t);
  }

  Future<void> tapText(WidgetTester t, String text) async {
    final f = find.text(text);
    await t.ensureVisible(f.first);
    await t.pumpAndSettle();
    await t.tap(f.first);
    await settle(t);
  }

  Future<void> enter(WidgetTester t, String key, String value) async {
    final field = find.descendant(of: find.byKey(Key(key)), matching: find.byType(EditableText));
    final target = field.evaluate().isNotEmpty ? field.first : find.byKey(Key(key)).first;
    await t.ensureVisible(target);
    await t.enterText(target, value);
    await t.pump();
  }

  Future<void> scrollTo(WidgetTester t, Finder f) async {
    await t.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
  }

  testWidgets('register, resume, analysis, jobs, compatibility, tracker, reminder', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    // Records reminders instead of showing the system permission dialog;
    // real notifications are checked separately on the emulator.
    final reminders = RecordingNotificationService();
    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          notificationServiceProvider.overrideWithValue(reminders),
        ],
        child: const ResumeCraftApp(),
      ),
    );
    await settle(t);

    // 1. Register.
    await tapText(t, 'Skip');
    await tapKey(t, 'go_register');
    await tapKey(t, 'role_seeker');
    await enter(t, 'register_name', 'Test Candidate');
    await enter(t, 'register_email', 'candidate@example.com');
    await enter(t, 'register_password', 'Password123');
    await enter(t, 'register_confirm', 'Password123');
    FocusManager.instance.primaryFocus?.unfocus();
    await tapKey(t, 'register_submit');
    expect(find.text('Quick actions'), findsOneWidget);

    // 2. Build a resume.
    await tapText(t, 'Create resume');
    await enter(t, 'field_title', 'Junior Designer CV');
    await tapKey(t, 'editor_next');
    expect(find.text('Add experience'), findsOneWidget);
    await tapText(t, 'Add experience');
    final expFields = find.byType(TextFormField);
    await t.enterText(expFields.at(0), 'Junior Designer');
    await t.enterText(expFields.at(1), 'Northwind Studio');
    await t.enterText(
      expFields.at(5),
      'designed screens in Figma\nran usability tests with 5 users',
    );
    await t.pump();
    await tapKey(t, 'editor_save');
    expect(find.text('Saved'), findsWidgets);
    await t.pageBack();
    await settle(t);

    // 3. Analyze it (asks for AI consent the first time).
    await tapText(t, 'Assistant');
    await tapText(t, 'Resume analysis');
    await tapKey(t, 'analyze_button');
    expect(find.text('How AI uses your resume'), findsOneWidget);
    await tapKey(t, 'ai_consent_agree');
    await settle(t);
    expect(find.byKey(const Key('analysis_score')), findsOneWidget);
    await scrollTo(t, find.byKey(const Key('save_score')));
    await tapKey(t, 'save_score');
    await t.pageBack();
    await settle(t);

    // 4. Search jobs.
    await tapText(t, 'Jobs');
    await tapKey(t, 'jobs_search_entry');
    await enter(t, 'job_keywords', 'designer');
    await tapKey(t, 'job_search_button');
    expect(find.textContaining('results'), findsOneWidget);
    await tapText(t, 'UI/UX Designer');

    // 5. Check compatibility and save the score to the tracker.
    await tapKey(t, 'open_compatibility');
    await tapKey(t, 'check_compatibility');
    expect(find.byKey(const Key('compatibility_score')), findsOneWidget);
    expect(find.text('You already show'), findsOneWidget);
    await scrollTo(t, find.byKey(const Key('save_match_to_tracker')));
    await tapKey(t, 'save_match_to_tracker');
    await t.pageBack();
    await settle(t);
    await t.pageBack();
    await settle(t);
    await t.pageBack();
    await settle(t);

    // 6. Open it in the tracker and set a follow-up reminder.
    await tapKey(t, 'tracker_entry');
    expect(find.textContaining('Match '), findsWidgets);
    await tapText(t, 'UI/UX Designer');
    await scrollTo(t, find.byKey(const Key('follow_up_3_days')));
    await tapKey(t, 'follow_up_3_days');
    await settle(t);
    // The tracked sample job already has an interview date, so both the
    // interview and the new follow-up reminder are scheduled.
    expect(reminders.scheduled.values.map((v) => v.$1), contains('Time to follow up'));
    expect(find.textContaining('reminders set'), findsOneWidget);
  });
}
