import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/domain/domain.dart';

/// `interviewSessions` collection: saved practice interviews and reports.
class FirestoreInterviewRepository implements InterviewRepository {
  FirestoreInterviewRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('interviewSessions');

  static Failure _err(Object e) =>
      Failure(FailureKind.storage, 'Could not save the interview session.', cause: e);

  @override
  Stream<List<InterviewSession>> watchSessions(String userId) => _col
      .where('userId', isEqualTo: userId)
      .snapshots()
      .map(
        (s) =>
            s.docs.map((d) => InterviewSession.fromMap(d.data())).toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );

  @override
  Future<Result<void>> saveSession(InterviewSession session) =>
      guard(() => _col.doc(session.sessionId).set(session.toMap()), onError: _err);

  @override
  Future<Result<void>> deleteSession(String sessionId) =>
      guard(() => _col.doc(sessionId).delete(), onError: _err);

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
