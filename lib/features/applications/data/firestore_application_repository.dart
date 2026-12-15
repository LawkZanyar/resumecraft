import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/domain/domain.dart';

/// `applications` collection, one document per tracked job.
class FirestoreApplicationRepository implements ApplicationRepository {
  FirestoreApplicationRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('applications');

  static Failure _err(Object e) => e is Failure
      ? e
      : e is FirebaseException && e.code == 'unavailable'
      ? const Failure.offline()
      : Failure(FailureKind.storage, 'Could not save the application.', cause: e);

  @override
  Stream<List<JobApplication>> watchApplications(String userId) =>
      _col.where('userId', isEqualTo: userId).snapshots().map((s) {
        return s.docs.map((d) => JobApplication.fromMap(d.data())).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      });

  @override
  Stream<List<JobApplication>> watchEmployerApplications(String employerId) =>
      _col.where('employerId', isEqualTo: employerId).snapshots().map((s) {
        return s.docs.map((d) => JobApplication.fromMap(d.data())).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      });

  /// Only status, notes and the response times change, as the rules require.
  @override
  Future<Result<void>> updateByEmployer({
    required String applicationId,
    required ApplicationStatus status,
    required String employerNotes,
  }) => guard(() async {
    final ref = _col.doc(applicationId);
    await _db.runTransaction((tx) async {
      final current = JobApplication.fromMap((await tx.get(ref)).data() ?? {});
      final now = DateTime.now().toUtc().toIso8601String();
      tx.update(ref, {
        'status': status.name,
        'employerNotes': employerNotes,
        'updatedAt': now,
        if (current.firstResponseAt == null && status != current.status) 'firstResponseAt': now,
      });
    });
  }, onError: _err);

  @override
  Future<Result<JobApplication>> addApplication(JobApplication application) => guard(() async {
    final existing = await _col
        .where('userId', isEqualTo: application.userId)
        .where('jobId', isEqualTo: application.jobId)
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      throw const Failure.validation('This job is already in your tracker.');
    }
    final ref = _col.doc();
    final saved = JobApplication.fromMap({...application.toMap(), 'applicationId': ref.id});
    await ref.set(saved.toMap());
    return saved;
  }, onError: _err);

  @override
  Future<Result<void>> updateApplication(JobApplication application) =>
      guard(() => _col.doc(application.applicationId).set(application.toMap()), onError: _err);

  @override
  Future<Result<void>> deleteApplication(String applicationId) =>
      guard(() => _col.doc(applicationId).delete(), onError: _err);

  @override
  Future<Result<void>> deleteAllForUser(String userId) => guard(() async {
    final docs = await _col.where('userId', isEqualTo: userId).get();
    final batch = _db.batch();
    for (final d in docs.docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }, onError: _err);
}
