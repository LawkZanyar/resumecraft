import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/providers/core_providers.dart';
import '../../../shared/data/fakes/fake_notification_repository.dart';
import '../../../shared/domain/domain.dart';
import '../../auth/data/account_providers.dart';
import 'firestore_notification_repository.dart';
import 'notification_prefs.dart';
import 'notification_service.dart';

/// Replaced in main.dart with an initialized instance.
final notificationServiceProvider = Provider<NotificationService>(
  (ref) => LocalNotificationService(),
);

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => AppConfig.useFakes
      ? FakeNotificationRepository()
      : FirestoreNotificationRepository(FirebaseFirestore.instance),
);

final notificationsProvider = StreamProvider.autoDispose<List<AppNotification>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(notificationRepositoryProvider).watchNotifications(uid);
});

enum ScheduleOutcome { scheduled, disabledInSettings, permissionDenied, inPast, failed }

/// Schedules reminders: checks the user's settings and permission, stores the
/// record, then schedules the local notification (Task 4.1).
class ReminderScheduler {
  ReminderScheduler(this._ref);

  final Ref _ref;

  NotificationService get _service => _ref.read(notificationServiceProvider);
  NotificationRepository get _repo => _ref.read(notificationRepositoryProvider);

  bool _enabledFor(NotificationType type) {
    final prefs = _ref.read(notificationPrefsProvider);
    return switch (type) {
      NotificationType.interview => prefs.interviewReminders,
      NotificationType.followUp => prefs.followUpReminders,
      NotificationType.deadline => prefs.deadlineReminders,
      NotificationType.general => true,
    };
  }

  Future<ScheduleOutcome> schedule(AppNotification n) async {
    if (!_enabledFor(n.type)) return ScheduleOutcome.disabledInSettings;
    if (!n.scheduledDate.isAfter(_ref.read(clockProvider)())) return ScheduleOutcome.inPast;
    if (!await _service.requestPermission()) return ScheduleOutcome.permissionDenied;
    final saved = await _repo.saveNotification(n);
    if (!saved.isOk) return ScheduleOutcome.failed;
    try {
      await _service.schedule(
        id: localIdFor(n.notificationId),
        title: n.title,
        body: n.message,
        when: n.scheduledDate,
      );
      return ScheduleOutcome.scheduled;
    } catch (_) {
      return ScheduleOutcome.failed;
    }
  }

  Future<void> cancel(String notificationId) async {
    await _service.cancel(localIdFor(notificationId));
    await _repo.deleteNotification(notificationId);
  }

  /// Cancels every reminder linked to one tracked application.
  Future<void> cancelForApplication(String applicationId) async {
    final uid = _ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    final all = await _repo.watchNotifications(uid).first;
    for (final n in all.where((n) => n.applicationId == applicationId)) {
      await cancel(n.notificationId);
    }
  }

  /// Re-schedules future reminders, e.g. after the app data was restored
  /// or the app was reinstalled. Android keeps scheduled reminders across
  /// reboots on its own (boot receiver).
  Future<int> rescheduleUpcoming(String userId) async {
    final now = _ref.read(clockProvider)();
    final all = await _repo.watchNotifications(userId).first;
    var count = 0;
    for (final n in all.where((n) => n.scheduledDate.isAfter(now))) {
      await _service.schedule(
        id: localIdFor(n.notificationId),
        title: n.title,
        body: n.message,
        when: n.scheduledDate,
      );
      count++;
    }
    return count;
  }

  /// Removes every local reminder and stored record (account deletion).
  Future<Result<void>> deleteAll(String userId) async {
    await _service.cancelAll();
    return _repo.deleteAllForUser(userId);
  }
}

final reminderSchedulerProvider = Provider<ReminderScheduler>(ReminderScheduler.new);
