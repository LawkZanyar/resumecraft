import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/domain/domain.dart';
import '../../notifications/data/notification_prefs.dart';
import '../../notifications/data/notification_providers.dart';

/// What happened when reminders were updated for one application.
class ReminderSync {
  const ReminderSync({this.interview, this.followUp});

  final ScheduleOutcome? interview;
  final ScheduleOutcome? followUp;

  String describe() {
    final parts = <String>[
      if (interview == ScheduleOutcome.scheduled) 'interview reminder set',
      if (followUp == ScheduleOutcome.scheduled) 'follow-up reminder set',
    ];
    if (interview == ScheduleOutcome.permissionDenied ||
        followUp == ScheduleOutcome.permissionDenied) {
      return 'Notifications are blocked, so no reminder was set.';
    }
    if (interview == ScheduleOutcome.disabledInSettings ||
        followUp == ScheduleOutcome.disabledInSettings) {
      parts.add('some reminders are turned off in Settings');
    }
    if (parts.isEmpty) return 'Saved.';
    final s = parts.join(', ');
    return '${s[0].toUpperCase()}${s.substring(1)}.';
  }
}

/// Re-creates the interview and follow-up reminders of [a] through the
/// shared notification service (Lawk's Task 4.1). Closed applications get none.
Future<ReminderSync> syncApplicationReminders(Ref ref, JobApplication a) async {
  final scheduler = ref.read(reminderSchedulerProvider);
  await scheduler.cancelForApplication(a.applicationId);
  if (a.status.isClosed) return const ReminderSync();
  final job = a.jobSnapshot;
  ScheduleOutcome? interview;
  ScheduleOutcome? followUp;
  final interviewAt = a.interviewDate;
  if (interviewAt != null) {
    final lead = Duration(hours: ref.read(notificationPrefsProvider).reminderLeadHours);
    var when = interviewAt.subtract(lead);
    // Interview sooner than the lead time: remind 15 minutes before instead.
    if (!when.isAfter(DateTime.now())) when = interviewAt.subtract(const Duration(minutes: 15));
    interview = await scheduler.schedule(
      AppNotification(
        notificationId: '${a.applicationId}-interview',
        userId: a.userId,
        title: 'Interview: ${job.title}',
        message: '${job.company} · ${_time(interviewAt)}. Good luck!',
        scheduledDate: when,
        type: NotificationType.interview,
        applicationId: a.applicationId,
      ),
    );
  }
  final followAt = a.followUpDate;
  if (followAt != null) {
    followUp = await scheduler.schedule(
      AppNotification(
        notificationId: '${a.applicationId}-followup',
        userId: a.userId,
        title: 'Time to follow up',
        message: '${job.title} at ${job.company}. Open the tracker to write a follow-up message.',
        scheduledDate: followAt,
        type: NotificationType.followUp,
        applicationId: a.applicationId,
      ),
    );
  }
  return ReminderSync(interview: interview, followUp: followUp);
}

String _time(DateTime d) =>
    '${d.day}/${d.month} at ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Lets widgets call [syncApplicationReminders] with their [WidgetRef].
final applicationRemindersProvider = Provider<Future<ReminderSync> Function(JobApplication)>(
  (ref) =>
      (a) => syncApplicationReminders(ref, a),
);
