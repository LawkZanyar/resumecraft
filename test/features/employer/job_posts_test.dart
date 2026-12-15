import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/features/applications/data/application_providers.dart';
import 'package:resumecraft/features/applications/presentation/viewmodels/apply_view_model.dart';
import 'package:resumecraft/features/applications/presentation/viewmodels/tracker_view_model.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/employer/presentation/viewmodels/employer_view_models.dart';
import 'package:resumecraft/features/employer/presentation/viewmodels/job_post_view_models.dart';
import 'package:resumecraft/features/employer/presentation/views/job_post_form_screen.dart';
import 'package:resumecraft/features/jobs/data/firestore_job_post_repository.dart';
import 'package:resumecraft/features/jobs/data/jobs_providers.dart';
import 'package:resumecraft/features/jobs/presentation/views/job_details_screen.dart';
import 'package:resumecraft/shared/data/fakes/fake_application_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_auth_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_job_post_repository.dart';
import 'package:resumecraft/shared/data/sample/sample_employer.dart';
import 'package:resumecraft/shared/data/sample/sample_resumes.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

const input = JobPostInput(
  title: 'Flutter Developer',
  location: 'Erbil, Iraq',
  employmentType: 'Full-time',
  description: 'Build mobile features for our hiring app with a small team.',
  requiredSkills: ['Flutter', 'Dart'],
  niceToHave: ['Firebase'],
  salaryMin: 800,
  salaryMax: 1000,
);

Future<ProviderContainer> container({required bool employer}) async {
  final c = ProviderContainer(
    overrides: [
      ...await baseOverrides(),
      jobPostRepositoryProvider.overrideWithValue(FakeJobPostRepository()),
      applicationRepositoryProvider.overrideWithValue(FakeApplicationRepository()),
    ],
  );
  addTearDown(c.dispose);
  final subs = [
    c.listen(currentProfileProvider, (_, _) {}),
    c.listen(applicationsProvider, (_, _) {}),
    c.listen(employerApplicationsProvider, (_, _) {}),
  ];
  addTearDown(() {
    for (final s in subs) {
      s.close();
    }
  });
  await c
      .read(authRepositoryProvider)
      .signIn(
        email: employer ? FakeAuthRepository.sampleEmployerEmail : FakeAuthRepository.sampleEmail,
        password: FakeAuthRepository.samplePassword,
      );
  for (var i = 0; i < 50 && c.read(currentProfileProvider).value == null; i++) {
    await Future<void>.delayed(Duration.zero);
  }
  return c;
}

void main() {
  group('JobPostInput', () {
    test('valid input has no problem', () => expect(input.validate(), isNull));

    test('missing parts and a reversed salary are reported', () {
      expect(
        const JobPostInput(
          title: 'x',
          location: 'Erbil',
          employmentType: 'Full-time',
          description: 'long enough description here',
          requiredSkills: ['Dart'],
        ).validate(),
        contains('title'),
      );
      expect(
        const JobPostInput(
          title: 'Developer',
          location: 'Erbil',
          employmentType: 'Full-time',
          description: 'long enough description here',
          requiredSkills: [],
        ).validate(),
        contains('required skill'),
      );
      expect(
        const JobPostInput(
          title: 'Developer',
          location: 'Erbil',
          employmentType: 'Full-time',
          description: 'long enough description here',
          requiredSkills: ['Dart'],
          salaryMin: 900,
          salaryMax: 500,
        ).validate(),
        contains('salary'),
      );
    });

    test('skills are trimmed and de-duplicated without caring about case', () {
      expect(cleanSkills([' Dart', 'dart', '', 'Flutter ']), ['Dart', 'Flutter']);
    });
  });

  group('job posts (employer)', () {
    test('creating a post stores it with the company and the employer id', () async {
      final c = await container(employer: true);
      final sub = c.listen(jobPostFormViewModelProvider, (_, _) {});
      addTearDown(sub.close);
      final id = await c.read(jobPostFormViewModelProvider.notifier).save(input);
      expect(id, isNotNull);
      final post = (await c.read(jobPostRepositoryProvider).watchPost(id!).first)!;
      expect(post.employerId, sampleEmployerId);
      expect(post.company, sampleCompanyName);
      expect(post.requirements, ['Flutter', 'Dart']);
      expect(post.isOpen, isTrue);
      expect(post.salaryText, contains('800'));
    });

    test('editing, closing, reopening and deleting a post', () async {
      final c = await container(employer: true);
      final sub = c.listen(jobPostFormViewModelProvider, (_, _) {});
      addTearDown(sub.close);
      final repo = c.read(jobPostRepositoryProvider);
      final post = (await repo.watchPost('nova-01').first)!;
      await c
          .read(jobPostFormViewModelProvider.notifier)
          .save(
            const JobPostInput(
              title: 'Senior Flutter Developer',
              location: 'Erbil',
              employmentType: 'Remote',
              description: 'Lead the mobile team of a fictional company.',
              requiredSkills: ['Flutter'],
            ),
            existing: post,
          );
      expect((await repo.watchPost('nova-01').first)!.title, 'Senior Flutter Developer');
      final vm = c.read(jobPostDetailsViewModelProvider('nova-01').notifier);
      await vm.setOpen(false);
      expect((await repo.watchPost('nova-01').first)!.isOpen, isFalse);
      expect((await repo.watchOpenPosts().first).any((j) => j.jobId == 'nova-01'), isFalse);
      await vm.setOpen(true);
      await vm.delete();
      expect(await repo.watchPost('nova-01').first, isNull);
    });

    test('the Firestore repository lists open posts and the employer\'s own', () async {
      final repo = FirestoreJobPostRepository(FakeFirebaseFirestore());
      final job = (await repo.createPost(
        const Job(
          jobId: '',
          title: 'Designer',
          company: 'Nova',
          location: 'Erbil',
          source: JobSource.employer,
          employerId: 'omar',
          requirements: ['Figma'],
        ),
      )).unwrap();
      expect((await repo.watchOpenPosts().first).single.jobId, job.jobId);
      expect((await repo.watchEmployerPosts('omar').first).single.title, 'Designer');
      await repo.setStatus(job.jobId, JobStatus.closed);
      expect(await repo.watchOpenPosts().first, isEmpty);
      await repo.deletePost(job.jobId);
      expect(await repo.watchPost(job.jobId).first, isNull);
    });
  });

  group('in-app applications', () {
    test('applying sends a resume snapshot; applying twice is refused', () async {
      final c = await container(employer: false);
      final sub = c.listen(applyViewModelProvider, (_, _) {});
      addTearDown(sub.close);
      final job = sampleEmployerPosts[3]; // not applied yet
      final resume = sampleResumes(sampleSeekerId, DateTime(2026)).first;
      final app = await c.read(applyViewModelProvider.notifier).apply(job, resume);
      expect(app, isNotNull);
      expect(app!.employerId, sampleEmployerId);
      expect(app.status, ApplicationStatus.applied);
      expect(app.resumeSnapshot!['title'], resume.title);
      expect(app.seekerName, 'Sara Ahmed');
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      final again = await c.read(applyViewModelProvider.notifier).apply(job, resume);
      expect(again, isNull);
      expect(c.read(applyViewModelProvider).error, isA<Failure>());
    });

    test('a job only "interested" in the tracker becomes the in-app application', () async {
      final c = await container(employer: false);
      final sub = c.listen(applyViewModelProvider, (_, _) {});
      addTearDown(sub.close);
      final job = sampleEmployerPosts[2];
      final repo = c.read(applicationRepositoryProvider);
      await repo.addApplication(
        JobApplication(
          applicationId: '',
          userId: sampleSeekerId,
          jobId: job.jobId,
          jobSnapshot: job,
          status: ApplicationStatus.interested,
          createdAt: DateTime(2026, 11, 20),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      final resume = sampleResumes(sampleSeekerId, DateTime(2026)).first;
      final app = await c.read(applyViewModelProvider.notifier).apply(job, resume);
      expect(app?.isInApp, isTrue);
      final mine = (await repo.watchApplications(sampleSeekerId).first)
          .where((a) => a.jobId == job.jobId)
          .toList();
      expect(mine.single.isInApp, isTrue);
    });

    test('the employer\'s status change reaches the seeker\'s tracker', () async {
      final repo = FakeApplicationRepository(clock: () => DateTime(2026, 11, 22));
      final seen = <ApplicationStatus>[];
      final sub = repo
          .watchApplications(sampleSeekerId)
          .listen(
            (l) => seen.add(l.firstWhere((a) => a.applicationId == 'sample-inapp-sara-2').status),
          );
      addTearDown(sub.cancel);
      await repo.updateByEmployer(
        applicationId: 'sample-inapp-sara-2',
        status: ApplicationStatus.interviewScheduled,
        employerNotes: 'Invite to interview',
      );
      await Future<void>.delayed(Duration.zero);
      expect(seen.last, ApplicationStatus.interviewScheduled);
      final lana = (await repo.watchEmployerApplications(sampleEmployerId).first).firstWhere(
        (a) => a.applicationId == 'sample-inapp-lana-1',
      );
      expect(lana.firstResponseAt, isNull);
      await repo.updateByEmployer(
        applicationId: 'sample-inapp-lana-1',
        status: ApplicationStatus.rejected,
        employerNotes: '',
      );
      final after = (await repo.watchEmployerApplications(sampleEmployerId).first).firstWhere(
        (a) => a.applicationId == 'sample-inapp-lana-1',
      );
      expect(after.firstResponseAt, DateTime(2026, 11, 22));
    });
  });

  group('screens', () {
    testWidgets('the post form refuses a post without required skills', (tester) async {
      final c = await pumpScreen(tester, const JobPostFormScreen());
      await c
          .read(authRepositoryProvider)
          .signIn(
            email: FakeAuthRepository.sampleEmployerEmail,
            password: FakeAuthRepository.samplePassword,
          );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('post_title')), 'Data Engineer');
      await tester.enterText(find.byKey(const Key('post_location')), 'Erbil');
      await tester.enterText(
        find.byKey(const Key('post_description')),
        'Build data pipelines for a fictional company.',
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('post_save')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('post_save')));
      await tester.pumpAndSettle();
      expect(find.text('Add at least one required skill.'), findsOneWidget);
    });

    testWidgets('a job seeker sees "Apply with my resume" on an employer post', (tester) async {
      final c = await pumpScreen(tester, JobDetailsScreen(jobId: sampleEmployerPosts[3].jobId));
      await signInSample(c);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('apply_in_app')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Apply with my resume'), findsOneWidget);
      expect(find.text('Message the employer'), findsOneWidget);
      expect(find.byKey(const Key('open_application_link')), findsNothing);
    });
  });
}
