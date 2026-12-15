import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/domain/domain.dart';

/// Employer job posts in the `jobs` collection, next to the read-only sample
/// jobs. Posts carry `employerId` and `status`; the security rules let only
/// employers create posts and only the owner change or delete them.
class FirestoreJobPostRepository implements JobPostRepository {
  FirestoreJobPostRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _clock;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('jobs');

  static Failure _err(Object e) => e is Failure
      ? e
      : e is FirebaseException && e.code == 'permission-denied'
      ? const Failure.permission('Only the employer who posted this job can change it.')
      : e is FirebaseException && e.code == 'unavailable'
      ? const Failure.offline()
      : Failure(FailureKind.storage, 'The job post could not be saved.', cause: e);

  static List<Job> _sorted(QuerySnapshot<Map<String, dynamic>> s) =>
      s.docs.map((d) => Job.fromMap(d.data())).toList()
        ..sort((a, b) => (b.postedAt ?? DateTime(0)).compareTo(a.postedAt ?? DateTime(0)));

  @override
  Stream<List<Job>> watchOpenPosts() => _col
      .where('status', isEqualTo: JobStatus.open.name)
      .snapshots()
      .map((s) => _sorted(s).where((j) => j.isEmployerPost).toList());

  @override
  Stream<List<Job>> watchEmployerPosts(String employerId) =>
      _col.where('employerId', isEqualTo: employerId).snapshots().map(_sorted);

  @override
  Stream<Job?> watchPost(String jobId) => _col.doc(jobId).snapshots().map((s) {
    if (!s.exists) return null;
    final j = Job.fromMap(s.data()!);
    return j.isEmployerPost ? j : null;
  });

  @override
  Future<Result<Job>> createPost(Job job) => guard(() async {
    final ref = _col.doc();
    final now = _clock().toUtc().toIso8601String();
    final saved = Job.fromMap({
      ...job.toMap(),
      'jobId': ref.id,
      'source': JobSource.employer.name,
      'postedAt': now,
      'updatedAt': now,
    });
    await ref.set(saved.toMap());
    return saved;
  }, onError: _err);

  @override
  Future<Result<void>> updatePost(Job job) => guard(
    () => _col.doc(job.jobId).set(job.copyWith(updatedAt: _clock()).toMap()),
    onError: _err,
  );

  @override
  Future<Result<void>> setStatus(String jobId, JobStatus status) => guard(
    () => _col.doc(jobId).update({
      'status': status.name,
      'updatedAt': _clock().toUtc().toIso8601String(),
    }),
    onError: _err,
  );

  @override
  Future<Result<void>> deletePost(String jobId) =>
      guard(() => _col.doc(jobId).delete(), onError: _err);
}
