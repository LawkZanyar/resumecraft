import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/routes.dart';
import 'package:resumecraft/app/theme/app_theme.dart';
import 'package:resumecraft/features/analytics/domain/analytics.dart';
import 'package:resumecraft/features/analytics/presentation/views/employer_analytics_screen.dart';
import 'package:resumecraft/features/analytics/presentation/widgets/charts.dart';
import 'package:resumecraft/features/applications/data/application_providers.dart';
import 'package:resumecraft/features/applications/presentation/views/stats_screen.dart';
import 'package:resumecraft/shared/data/fakes/fake_application_repository.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/landscape.dart';
import '../../helpers/test_app.dart';
import '../employer/employer_dashboard_test.dart' show signInEmployer;

final now = DateTime(2026, 12, 16, 12); // a Wednesday

JobApplication app(
  String id,
  ApplicationStatus status, {
  required DateTime applied,
  DateTime? answered,
  String jobId = 'j1',
}) => JobApplication(
  applicationId: id,
  userId: 'u',
  jobId: jobId,
  jobSnapshot: Job(
    jobId: jobId,
    title: 'Job $jobId',
    company: 'Nova',
    location: 'Erbil',
    source: JobSource.employer,
  ),
  status: status,
  applicationDate: applied,
  createdAt: applied,
  firstResponseAt: answered,
);

void main() {
  test('weeks are counted from Monday, oldest first, 8 of them', () {
    final weeks = weeklyCounts([
      now,
      now.subtract(const Duration(days: 1)),
      DateTime(2026, 12, 7),
    ], now);
    expect(weeks, hasLength(8));
    expect(weeks.last.weekStart, DateTime(2026, 12, 14));
    expect(weeks.last.count, 2);
    expect(weeks[6].count, 1);
    expect(weeks.first.count, 0);
  });

  group('SeekerAnalytics', () {
    final apps = [
      app('a', ApplicationStatus.interested, applied: now),
      app(
        'b',
        ApplicationStatus.underReview,
        applied: now.subtract(const Duration(days: 10)),
        answered: now.subtract(const Duration(days: 8)),
      ),
      app(
        'c',
        ApplicationStatus.interviewScheduled,
        applied: now.subtract(const Duration(days: 3)),
        answered: now.subtract(const Duration(days: 2)),
      ),
      app('d', ApplicationStatus.applied, applied: now.subtract(const Duration(days: 40))),
    ];

    test('response rate and days to first answer use sent applications only', () {
      final s = SeekerAnalytics.from(apps, now);
      expect(s.submitted, 3);
      expect(s.responded, 2);
      expect(s.responseRate, 67);
      expect(s.averageDaysToResponse, closeTo(1.5, 0.01));
      expect(s.byStatus[ApplicationStatus.interested], 1);
    });

    test('the summary describes the trend in plain words', () {
      final s = SeekerAnalytics.from(apps, now);
      expect(s.summary.first, contains('More applications in the last 4 weeks (2)'));
      expect(s.summary, contains('Employers answered 2 of 3 applications (67%).'));
      expect(SeekerAnalytics.from(const [], now).summary.single, contains('Add jobs'));
    });
  });

  test('EmployerAnalytics: funnel, applicants per job, answer time, waiting', () {
    final posts = [
      const Job(
        jobId: 'j1',
        title: 'Flutter dev',
        company: 'Nova',
        location: 'Erbil',
        source: JobSource.employer,
      ),
      const Job(
        jobId: 'j2',
        title: 'Designer',
        company: 'Nova',
        location: 'Erbil',
        source: JobSource.employer,
      ),
    ];
    final apps = [
      app('a', ApplicationStatus.applied, applied: now),
      app(
        'b',
        ApplicationStatus.interviewScheduled,
        applied: now.subtract(const Duration(days: 4)),
        answered: now.subtract(const Duration(days: 1)),
      ),
      app('c', ApplicationStatus.accepted, applied: now, answered: now, jobId: 'j2'),
    ];
    final e = EmployerAnalytics.from(posts, apps, now);
    expect([for (final f in e.funnel) f.count], [3, 2, 2, 1]);
    expect(e.perJob.first, ('Flutter dev', 2));
    expect(e.waiting, 1);
    expect(e.averageDaysToResponse, closeTo(1.5, 0.01));
    expect(e.summary, contains('"Flutter dev" has the most applicants (2).'));
  });

  testWidgets('the seeker sees charts and a trend summary', (tester) async {
    final c = await pumpScreen(
      tester,
      const StatsScreen(),
      overrides: [applicationRepositoryProvider.overrideWithValue(FakeApplicationRepository())],
    );
    await signInSample(c);
    await tester.pumpAndSettle();
    expect(find.text('Response rate'), findsOneWidget);
    expect(find.byKey(const Key('trend_summary')), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    await tester.scrollUntilVisible(find.byType(PieChart), 200);
    expect(find.byType(PieChart), findsOneWidget);
  });

  testWidgets('the employer sees the funnel, applicants per job and weekly chart', (tester) async {
    final c = await pumpScreen(tester, const EmployerAnalyticsScreen());
    await signInEmployer(c);
    await tester.pumpAndSettle();
    expect(find.text('Hiring funnel'), findsOneWidget);
    expect(find.text('Applicants per job'), findsOneWidget);
    expect(find.text('Offer'), findsOneWidget);
    await tester.scrollUntilVisible(find.byType(BarChart), 200);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('charts render in dark mode and in landscape', (tester) async {
    setLandscapePhone(tester);
    final c = await pumpSignedInApp(tester, employer: true);
    await expectFitsAt(tester, c, Routes.employerAnalytics);
    final c2 = await pumpSignedInApp(tester);
    await expectFitsAt(tester, c2, Routes.trackerStats);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: WeeklyChart(weeks: weeklyCounts([now], now), label: 'test'),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(BarChart), findsOneWidget);
    // Let sample-data delays of the closed screens finish.
    await tester.pump(const Duration(seconds: 2));
  });
}
