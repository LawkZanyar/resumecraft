import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../../shared/domain/domain.dart';
import '../../../auth/data/account_providers.dart';
import '../../data/notification_prefs.dart';
import '../../data/notification_providers.dart';

/// ViewModel of the notification settings: which reminders are on, how early
/// interview reminders come, and a test reminder.
class NotificationSettingsViewModel extends Notifier<NotificationPrefs> {
  @override
  NotificationPrefs build() => ref.watch(notificationPrefsProvider);

  Future<void> update(NotificationPrefs prefs) =>
      ref.read(notificationPrefsProvider.notifier).update(prefs);

  /// Schedules a reminder one minute from now; null when nobody is signed in.
  Future<ScheduleOutcome?> sendTestReminder() async {
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return null;
    final when = ref.read(clockProvider)().add(const Duration(minutes: 1));
    return ref
        .read(reminderSchedulerProvider)
        .schedule(
          AppNotification(
            notificationId: 'test-${ref.read(uuidProvider).v4()}',
            userId: uid,
            title: 'ResumeCraft test reminder',
            message: 'Reminders are working on this phone.',
            scheduledDate: when,
          ),
        );
  }
}

final notificationSettingsViewModelProvider =
    NotifierProvider<NotificationSettingsViewModel, NotificationPrefs>(
      NotificationSettingsViewModel.new,
    );

/// ViewModel of the reminders list: the user's stored reminders, cancel an
/// upcoming one, mark a past one as read.
class RemindersViewModel extends Notifier<AsyncValue<List<AppNotification>>> {
  @override
  AsyncValue<List<AppNotification>> build() => ref.watch(notificationsProvider);

  void retry() => ref.invalidate(notificationsProvider);

  Future<void> cancel(String notificationId) =>
      ref.read(reminderSchedulerProvider).cancel(notificationId);

  Future<void> markRead(String notificationId) async {
    await ref.read(notificationRepositoryProvider).markRead(notificationId);
  }
}

final remindersViewModelProvider =
    NotifierProvider.autoDispose<RemindersViewModel, AsyncValue<List<AppNotification>>>(
      RemindersViewModel.new,
    );
