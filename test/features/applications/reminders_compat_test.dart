import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:resumecraft/features/ai/data/ai_providers.dart';
import 'package:resumecraft/features/ai/data/checked_ai_service.dart';
import 'package:resumecraft/features/ai/data/fake_ai_service.dart';
import 'package:resumecraft/features/ai_assistant/presentation/views/compatibility_screen.dart';
import 'package:resumecraft/features/applications/data/application_providers.dart';
import 'package:resumecraft/features/applications/data/application_reminders.dart';
import 'package:resumecraft/features/applications/presentation/viewmodels/tracker_view_model.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/jobs/data/jobs_providers.dart';
import 'package:resumecraft/features/notifications/data/notification_providers.dart';
import 'package:resumecraft/features/notifications/data/notification_service.dart';
import 'package:resumecraft/features/resume/data/resume_providers.dart';
import 'package:resumecraft/shared/data/fakes/fake_application_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_job_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_notification_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_profile_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_resume_repository.dart';
import 'package:resumecraft/shared/data/sample/sample_jobs.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

Future<ProviderContainer> makeContainer({bool consent = true}) async {
  final profiles = FakeProfileRepository();
  final base = await baseOverrides();
  final c = ProviderContainer(
    overrides: [
      ...base,
      notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
      applicationRepositoryProvider.overrideWithValue(
        FakeApplicationRepository(seedSamples: false),
      ),
      jobRepositoryProvider.overrideWithValue(FakeJobRepository(latency: Duration.zero)),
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
  return c;
}

void main() {
  group('application reminders', () {
    JobApplication app({DateTime? interview, DateTime? followUp, ApplicationStatus? status}) =>
        JobApplication(
          applicationId: 'a1',
          userId: 'sample-user',
          jobId: sampleJobs[1].jobId,
          jobSnapshot: sampleJobs[1],
          status: status ?? ApplicationStatus.interviewScheduled,
          interviewDate: interview,
          followUpDate: followUp,
          createdAt: DateTime(2026),
        );

    test('schedules interview (with lead time) and follow-up reminders', () async {
      final c = await makeContainer();
      final local = c.read(notificationServiceProvider) as RecordingNotificationService;
      final interview = DateTime.now().add(const Duration(days: 3));
      final follow = DateTime.now().add(const Duration(days: 5));
      final r = await c.read(applicationRemindersProvider)(
        app(interview: interview, followUp: follow),
      );
      expect(r.interview, ScheduleOutcome.scheduled);
      expect(r.followUp, ScheduleOutcome.scheduled);
      expect(local.scheduled, hasLength(2));
      final times = local.scheduled.values.map((v) => v.$2).toList();
      expect(times, contains(interview.subtract(const Duration(hours: 24))));
      expect(times, contains(follow));
      expect(r.describe(), contains('reminder set'));
    });

    test('updating dates replaces old reminders; closing the application cancels them', () async {
      final c = await makeContainer();
      final local = c.read(notificationServiceProvider) as RecordingNotificationService;
      final sync = c.read(applicationRemindersProvider);
      await sync(app(followUp: DateTime.now().add(const Duration(days: 2))));
      await sync(app(followUp: DateTime.now().add(const Duration(days: 4))));
      expect(local.scheduled, hasLength(1));
      await sync(
        app(
          followUp: DateTime.now().add(const Duration(days: 4)),
          status: ApplicationStatus.rejected,
        ),
      );
      expect(local.scheduled, isEmpty);
    });

    test('an interview sooner than the lead time is reminded 15 minutes before', () async {
      final c = await makeContainer();
      final local = c.read(notificationServiceProvider) as RecordingNotificationService;
      final soon = DateTime.now().add(const Duration(hours: 2));
      await c.read(applicationRemindersProvider)(app(interview: soon));
      expect(local.scheduled.values.single.$2, soon.subtract(const Duration(minutes: 15)));
    });
  });

  testWidgets('compatibility screen scores a resume against a job and saves to tracker', (
    tester,
  ) async {
    final c = await makeContainer();
    // Keep the profile loaded, as the app shell does.
    c.listen(currentProfileProvider, (_, _) {});
    c.listen(applicationsProvider, (_, _) {});
    final job = sampleJobs[1];
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => CompatibilityScreen(jobId: job.jobId),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('check_compatibility')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('You already show'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('You already show'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('save_match_to_tracker')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const Key('save_match_to_tracker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_match_to_tracker')));
    await tester.pumpAndSettle();
    final apps = c.read(applicationsProvider).value!;
    expect(apps.single.jobId, job.jobId);
    expect(apps.single.matchScore, isNotNull);
  });
}
