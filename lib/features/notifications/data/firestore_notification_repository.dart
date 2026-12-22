import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/domain/domain.dart';

/// `notifications` collection: stored reminder records.
class FirestoreNotificationRepository implements NotificationRepository {
  FirestoreNotificationRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('notifications');

  static Failure _err(Object e) =>
      Failure(FailureKind.storage, 'Could not save the reminder.', cause: e);

  @override
  Stream<List<AppNotification>> watchNotifications(String userId) => _col
      .where('userId', isEqualTo: userId)
      .snapshots()
      .map(
        (s) =>
            s.docs.map((d) => AppNotification.fromMap(d.data())).toList()
              ..sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate)),
      );

  @override
  Future<Result<void>> saveNotification(AppNotification notification) =>
      guard(() => _col.doc(notification.notificationId).set(notification.toMap()), onError: _err);

  @override
  Future<Result<void>> markRead(String notificationId) =>
      guard(() => _col.doc(notificationId).update({'isRead': true}), onError: _err);

  @override
  Future<Result<void>> deleteNotification(String notificationId) =>
      guard(() => _col.doc(notificationId).delete(), onError: _err);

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
