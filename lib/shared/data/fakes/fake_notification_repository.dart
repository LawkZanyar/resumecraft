import 'dart:async';

import '../../domain/domain.dart';
import 'fake_stream.dart';

/// In-memory reminder records.
class FakeNotificationRepository implements NotificationRepository {
  final Map<String, AppNotification> _items = {};
  final StreamController<void> _changes = StreamController.broadcast();

  @override
  Stream<List<AppNotification>> watchNotifications(String userId) => watchWithInitial(
    () =>
        _items.values.where((n) => n.userId == userId).toList()
          ..sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate)),
    _changes.stream,
  );

  @override
  Future<Result<void>> saveNotification(AppNotification notification) async {
    _items[notification.notificationId] = notification;
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> markRead(String notificationId) async {
    final n = _items[notificationId];
    if (n != null) _items[notificationId] = n.copyWith(isRead: true);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteNotification(String notificationId) async {
    _items.remove(notificationId);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteAllForUser(String userId) async {
    _items.removeWhere((_, n) => n.userId == userId);
    _changes.add(null);
    return const Result.ok(null);
  }
}
