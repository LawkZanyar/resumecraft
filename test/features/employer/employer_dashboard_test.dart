import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/employer/presentation/viewmodels/company_profile_view_model.dart';
import 'package:resumecraft/features/employer/presentation/viewmodels/employer_view_models.dart';
import 'package:resumecraft/features/employer/presentation/views/applicants_screen.dart';
import 'package:resumecraft/features/employer/presentation/views/employer_dashboard_screen.dart';
import 'package:resumecraft/features/employer/presentation/views/my_jobs_screen.dart';
import 'package:resumecraft/shared/data/fakes/fake_auth_repository.dart';
import 'package:resumecraft/shared/data/sample/sample_employer.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

Future<void> signInEmployer(ProviderContainer c) => c
    .read(authRepositoryProvider)
    .signIn(
      email: FakeAuthRepository.sampleEmployerEmail,
      password: FakeAuthRepository.samplePassword,
    );

void main() {
  test('dashboard numbers come from the posts and applicants', () {
    final now = DateTime(2026, 11, 20);
    final apps = sampleEmployerApplications(now);
    final d = EmployerDashboard.from(
      companyName: 'Nova',
      posts: [
        ...sampleEmployerPosts,
        sampleEmployerPosts.first.copyWith(status: JobStatus.closed),
      ],
      apps: apps,
      now: now,
    );
    expect(d.openJobs, 4);
    expect(d.closedJobs, 1);
    expect(d.applicants, 4);
    expect(d.newApplicants, 2); // two "Applied" within 7 days
    expect(d.byStatus[ApplicationStatus.interviewScheduled], 1);
    expect(d.byStatus[ApplicationStatus.underReview], 1);
    expect(d.recent.length, 3);
  });

  testWidgets('employer dashboard shows the company and the hiring numbers', (tester) async {
    final c = await pumpScreen(tester, const EmployerDashboardScreen());
    await signInEmployer(c);
    await tester.pumpAndSettle();
    expect(find.text(sampleCompanyName), findsOneWidget);
    expect(find.text('Open jobs'), findsOneWidget);
    expect(find.text('Applicants by status'), findsOneWidget);
    expect(find.text('Interview'), findsWidgets);
  });

  testWidgets('My Jobs lists the posts with applicant counts', (tester) async {
    final c = await pumpScreen(tester, const MyJobsScreen());
    await signInEmployer(c);
    await tester.pumpAndSettle();
    expect(find.text('Mobile Developer (Flutter)'), findsOneWidget);
    expect(find.text('2 applicants'), findsOneWidget);
  });

  testWidgets('Applicants can be filtered by job', (tester) async {
    final c = await pumpScreen(tester, const ApplicantsScreen());
    await signInEmployer(c);
    await tester.pumpAndSettle();
    expect(find.text('Lana Karim (Sample)'), findsOneWidget);
    expect(find.text('Ahmed Saleh (Sample)'), findsOneWidget);
    final chip = find.widgetWithText(ChoiceChip, 'Junior Data Analyst', skipOffstage: false);
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('Ahmed Saleh (Sample)'), findsOneWidget);
    expect(find.text('Lana Karim (Sample)'), findsNothing);
  });

  test('company details are saved on the profile', () async {
    final c = ProviderContainer(overrides: await baseOverrides());
    addTearDown(c.dispose);
    final sub = c.listen(currentProfileProvider, (_, _) {});
    addTearDown(sub.close);
    await signInEmployer(c);
    for (var i = 0; i < 50 && c.read(currentProfileProvider).value == null; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    final vm = c.listen(companyProfileViewModelProvider, (_, _) {});
    addTearDown(vm.close);
    final ok = await c
        .read(companyProfileViewModelProvider.notifier)
        .save(
          profile: c.read(currentProfileProvider).value!,
          companyName: '  Nova Labs ',
          companyLocation: 'Duhok',
          companyDescription: 'Made-up company.',
        );
    expect(ok, isTrue);
    final saved = await c.read(profileRepositoryProvider).watchProfile(sampleEmployerId).first;
    expect(saved!.companyName, 'Nova Labs');
    expect(saved.companyLocation, 'Duhok');
    expect(saved.role, UserRole.employer);
  });
}
