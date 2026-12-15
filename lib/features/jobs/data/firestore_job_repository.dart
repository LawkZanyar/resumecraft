import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/data/fakes/fake_job_repository.dart';
import '../../../shared/domain/domain.dart';

/// Reads the labeled sample jobs seeded into the `jobs` collection
/// (scripts/seed_jobs.js) and stores saved jobs in `users/{uid}/savedJobs`.
class FirestoreJobRepository implements JobRepository {
  FirestoreJobRepository(this._db);

  final FirebaseFirestore _db;
  List<Job>? _cache;

  CollectionReference<Map<String, dynamic>> _saved(String uid) =>
      _db.collection('users').doc(uid).collection('savedJobs');

  static Failure _err(Object e) => e is FirebaseException && e.code == 'unavailable'
      ? const Failure.offline()
      : Failure(FailureKind.network, 'Could not load jobs.', cause: e);

  Future<List<Job>> _all() async {
    final cached = _cache;
    if (cached != null) return cached;
    final snap = await _db.collection('jobs').get();
    return _cache = snap.docs.map((d) => Job.fromMap(d.data())).toList();
  }

  @override
  Future<Result<JobSearchPage>> searchJobs(JobQuery query) => guard(() async {
    final all = FakeJobRepository.filter(await _all(), query);
    final start = (query.page - 1) * query.pageSize;
    final page = all.skip(start).take(query.pageSize).toList();
    return JobSearchPage(
      jobs: page,
      page: query.page,
      hasMore: start + page.length < all.length,
      source: JobSource.sample,
      totalCount: all.length,
      notice: 'Showing the sample job database. Companies are fictional.',
    );
  }, onError: _err);

  @override
  Future<Result<Job>> getJob(String jobId) => guard(() async {
    final d = await _db.collection('jobs').doc(jobId).get();
    if (!d.exists) throw const Failure.notFound('This job is no longer available.');
    return Job.fromMap(d.data()!);
  }, onError: (e) => e is Failure ? e : _err(e));

  @override
  Stream<List<Job>> watchSavedJobs(String userId) =>
      _saved(userId).snapshots().map((s) => s.docs.map((d) => Job.fromMap(d.data())).toList());

  @override
  Future<Result<void>> saveJob(String userId, Job job) =>
      guard(() => _saved(userId).doc(job.jobId).set(job.toMap()), onError: _err);

  @override
  Future<Result<void>> removeSavedJob(String userId, String jobId) =>
      guard(() => _saved(userId).doc(jobId).delete(), onError: _err);

  @override
  Future<Result<void>> deleteAllForUser(String userId) => guard(() async {
    final docs = await _saved(userId).get();
    final batch = _db.batch();
    for (final d in docs.docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }, onError: _err);
}
