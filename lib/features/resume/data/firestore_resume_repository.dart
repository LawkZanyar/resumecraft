import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/domain/domain.dart';

/// `resumes` collection. Each document carries `userId`, which the security
/// rules check, and every query filters on it.
class FirestoreResumeRepository implements ResumeRepository {
  FirestoreResumeRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _clock;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('resumes');

  static Failure _err(Object e) => e is FirebaseException && e.code == 'unavailable'
      ? const Failure.offline()
      : Failure(FailureKind.storage, 'Could not save your resume.', cause: e);

  @override
  Stream<List<Resume>> watchResumes(String userId) =>
      _col.where('userId', isEqualTo: userId).snapshots().map((s) {
        final list = s.docs.map((d) => Resume.fromMap(d.data())).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        return list;
      });

  /// Ids of the user's resumes with changes saved on the phone but not yet
  /// sent (offline). Shown as "Waiting to sync".
  Stream<Set<String>> watchPendingIds(String userId) => _col
      .where('userId', isEqualTo: userId)
      .snapshots(includeMetadataChanges: true)
      .map(
        (s) => {
          for (final d in s.docs)
            if (d.metadata.hasPendingWrites) d.id,
        },
      );

  @override
  Future<Result<Resume>> getResume(String resumeId) => guard(() async {
    final d = await _col.doc(resumeId).get();
    if (!d.exists) throw const Failure.notFound('This resume no longer exists.');
    return Resume.fromMap(d.data()!);
  }, onError: _err);

  @override
  Future<Result<Resume>> saveResume(Resume resume) => guard(() async {
    final ref = resume.resumeId.isEmpty ? _col.doc() : _col.doc(resume.resumeId);
    final saved = resume.copyWith(resumeId: ref.id, updatedAt: _clock());
    await ref.set(saved.toMap());
    return saved;
  }, onError: _err);

  @override
  Future<Result<Resume>> duplicateResume(String resumeId) => guard(() async {
    final original = (await getResume(resumeId)).unwrap();
    final now = _clock();
    final ref = _col.doc();
    final copy = original.copyWith(
      resumeId: ref.id,
      title: '${original.title} (copy)',
      isSample: false,
      createdAt: now,
      updatedAt: now,
    );
    await ref.set(copy.toMap());
    return copy;
  }, onError: _err);

  @override
  Future<Result<void>> renameResume(String resumeId, String title) => guard(
    () => _col.doc(resumeId).update({
      'title': title,
      'updatedAt': _clock().toUtc().toIso8601String(),
    }),
    onError: _err,
  );

  @override
  Future<Result<void>> deleteResume(String resumeId) =>
      guard(() => _col.doc(resumeId).delete(), onError: _err);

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
