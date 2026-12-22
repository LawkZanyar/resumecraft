import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/core/widgets/swipe_to_delete.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/applications/data/application_providers.dart';
import 'package:resumecraft/features/applications/presentation/views/tracker_screen.dart';
import 'package:resumecraft/features/applications/presentation/widgets/application_widgets.dart';
import 'package:resumecraft/features/employer/presentation/views/my_jobs_screen.dart';
import 'package:resumecraft/features/jobs/data/jobs_providers.dart';
import 'package:resumecraft/features/jobs/presentation/widgets/job_card.dart';
import 'package:resumecraft/shared/data/fakes/fake_application_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_job_post_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_job_repository.dart';
import 'package:resumecraft/shared/data/sample/sample_employer.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';
import '../employer/employer_dashboard_test.dart' show signInEmployer;

void main() {
  group('tracker', () {
    testWidgets('swipe left removes an application, with Undo first', (tester) async {
      final repo = FakeApplicationRepository();
      final c = await pumpScreen(
        tester,
        const TrackerScreen(),
        overrides: [applicationRepositoryProvider.overrideWithValue(repo)],
      );
      await signInSample(c);
      await tester.pumpAndSettle();
      Future<int> count() async =>
          (await tester.runAsync(() => repo.watchApplications(sampleSeekerId).first))!.length;
      final before = await count();
      final card = find.byType(ApplicationCard).first;
      await tester.drag(card, const Offset(-700, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('removed from the tracker'), findsOneWidget);
      expect(await count(), before, reason: 'not deleted while Undo is offered');
      await tester.pump(undoWindow + const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(await count(), before - 1);
    });
  });

  group('My Jobs', () {
    testWidgets('swipe left deletes a post after the Undo time', (tester) async {
      final posts = FakeJobPostRepository();
      final c = await pumpScreen(
        tester,
        const MyJobsScreen(),
        overrides: [jobPostRepositoryProvider.overrideWithValue(posts)],
      );
      await signInEmployer(c);
      await tester.pumpAndSettle();
      const title = 'Mobile Developer (Flutter)';
      await tester.drag(find.text(title), const Offset(-700, 0));
      await tester.pumpAndSettle();
      expect(find.text(title), findsNothing);
      await tester.pump(undoWindow + const Duration(seconds: 1));
      await tester.pumpAndSettle();
      final left = await tester.runAsync(() => posts.watchEmployerPosts(sampleEmployerId).first);
      expect(left!.map((j) => j.title), isNot(contains(title)));
    });

    testWidgets('long-press a post to close it', (tester) async {
      final posts = FakeJobPostRepository();
      final c = await pumpScreen(
        tester,
        const MyJobsScreen(),
        overrides: [jobPostRepositoryProvider.overrideWithValue(posts)],
      );
      await signInEmployer(c);
      await tester.pumpAndSettle();
      await tester.longPress(find.text('Mobile Developer (Flutter)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('post_sheet_toggle')));
      await tester.pumpAndSettle();
      final all = await tester.runAsync(() => posts.watchEmployerPosts(sampleEmployerId).first);
      final post = all!.firstWhere((j) => j.title == 'Mobile Developer (Flutter)');
      expect(post.status, JobStatus.closed);
    });
  });

  testWidgets('long-press a job card to save it', (tester) async {
    final jobs = FakeJobRepository(latency: Duration.zero);
    final job = sampleEmployerPosts.first;
    final c = await pumpScreen(
      tester,
      Scaffold(body: JobCard(job: job)),
      overrides: [jobRepositoryProvider.overrideWithValue(jobs)],
    );
    c.listen(currentUserIdProvider, (_, _) {}); // the app shell keeps it alive
    await signInSample(c);
    await tester.pumpAndSettle();
    await tester.longPress(find.text(job.title));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('job_sheet_track')), findsOneWidget);
    await tester.tap(find.byKey(const Key('job_sheet_save')));
    await tester.pumpAndSettle();
    final saved = await tester.runAsync(() => jobs.watchSavedJobs(sampleSeekerId).first);
    expect(saved!.map((j) => j.jobId), contains(job.jobId));
  });
}
