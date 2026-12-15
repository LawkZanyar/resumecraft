import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:resumecraft/features/applications/data/firestore_application_repository.dart';
import 'package:resumecraft/features/jobs/data/firestore_job_repository.dart';
import 'package:resumecraft/features/jobs/data/jooble_job_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_job_repository.dart';
import 'package:resumecraft/shared/data/sample/sample_jobs.dart';
import 'package:resumecraft/shared/domain/domain.dart';

JoobleJobRepository jooble(http.Client client) => JoobleJobRepository(
  proxyUrl: 'https://proxy.example',
  fallback: FakeJobRepository(latency: Duration.zero),
  client: client,
);

void main() {
  group('JoobleJobRepository', () {
    test('maps live listings, labels the source and pages', () async {
      Map<String, Object?>? sent;
      final repo = jooble(
        MockClient((req) async {
          sent = jsonDecode(req.body) as Map<String, Object?>;
          expect(req.url.toString(), 'https://proxy.example/search');
          return http.Response(
            jsonEncode({
              'totalCount': 45,
              'jobs': [
                {
                  'id': '7',
                  'title': 'Flutter Developer',
                  'company': 'Acme GmbH',
                  'location': 'Berlin',
                  'snippet': 'Build apps',
                  'link': 'https://jooble.org/desc/7',
                  'updated': '2026-11-01T00:00:00',
                },
              ],
            }),
            200,
          );
        }),
      );
      final page = (await repo.searchJobs(
        const JobQuery(keywords: 'flutter', location: 'Berlin'),
      )).unwrap();
      expect(sent, {'keywords': 'flutter', 'location': 'Berlin', 'page': 1});
      expect(page.source, JobSource.jooble);
      expect(page.hasMore, isTrue);
      final job = page.jobs.single;
      expect(job.jobId, 'jooble-7');
      expect(job.isSample, isFalse);
      expect(job.locationIsApproximate, isTrue);
      expect((await repo.getJob('jooble-7')).unwrap().title, 'Flutter Developer');
    });

    test('falls back to labeled sample jobs on server errors', () async {
      final repo = jooble(
        MockClient((_) async => http.Response('{"error":"upstream_error"}', 502)),
      );
      final page = (await repo.searchJobs(const JobQuery(keywords: 'designer'))).unwrap();
      expect(page.source, JobSource.sample);
      expect(page.jobs.every((j) => j.isSample), isTrue);
      expect(page.notice, contains('unavailable'));
    });

    test('falls back when nothing matches or the reply is malformed', () async {
      final empty = jooble(
        MockClient((_) async => http.Response('{"totalCount":0,"jobs":[]}', 200)),
      );
      expect(
        (await empty.searchJobs(const JobQuery(keywords: 'x'))).unwrap().notice,
        contains('No live'),
      );
      final bad = jooble(MockClient((_) async => http.Response('<html>', 200)));
      expect((await bad.searchJobs(const JobQuery())).isOk, isFalse);
    });

    test('falls back when offline', () async {
      final repo = jooble(MockClient((_) async => throw http.ClientException('offline')));
      final page = (await repo.searchJobs(const JobQuery())).unwrap();
      expect(page.source, JobSource.sample);
    });
  });

  group('Firestore job and application repositories', () {
    test('jobs are read from the seeded collection and saved per user', () async {
      final db = FakeFirebaseFirestore();
      for (final j in sampleJobs) {
        await db.collection('jobs').doc(j.jobId).set(j.toMap());
      }
      final repo = FirestoreJobRepository(db);
      final page = (await repo.searchJobs(const JobQuery(category: 'Design'))).unwrap();
      expect(page.jobs, isNotEmpty);
      expect(page.jobs.every((j) => j.category == 'Design' && j.isSample), isTrue);
      await repo.saveJob('u1', page.jobs.first);
      expect(await repo.watchSavedJobs('u1').first, hasLength(1));
      await repo.deleteAllForUser('u1');
      expect(await repo.watchSavedJobs('u1').first, isEmpty);
    });

    test('applications persist with status, dates and notes', () async {
      final repo = FirestoreApplicationRepository(FakeFirebaseFirestore());
      final a = (await repo.addApplication(
        JobApplication(
          applicationId: '',
          userId: 'u1',
          jobId: sampleJobs.first.jobId,
          jobSnapshot: sampleJobs.first,
          status: ApplicationStatus.interested,
          createdAt: DateTime(2026),
        ),
      )).unwrap();
      expect((await repo.addApplication(a)).failureOrNull?.kind, FailureKind.validation);
      await repo.updateApplication(
        a.copyWith(
          status: ApplicationStatus.interviewScheduled,
          interviewDate: DateTime(2026, 12, 1, 10),
          notes: 'Bring portfolio',
        ),
      );
      final list = await repo.watchApplications('u1').first;
      expect(list.single.status, ApplicationStatus.interviewScheduled);
      expect(list.single.interviewDate, DateTime(2026, 12, 1, 10));
      expect(list.single.notes, 'Bring portfolio');
      expect(await repo.watchApplications('u2').first, isEmpty);
      await repo.deleteAllForUser('u1');
      expect(await repo.watchApplications('u1').first, isEmpty);
    });
  });
}
