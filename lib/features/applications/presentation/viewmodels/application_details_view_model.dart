import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../notifications/data/notification_providers.dart';
import '../../data/application_providers.dart';
import '../../data/application_reminders.dart';

/// Upcoming reminders scheduled for one application.
final applicationRemindersListProvider = Provider.autoDispose.family<List<AppNotification>, String>(
  (ref, applicationId) {
    final now = DateTime.now();
    return (ref.watch(notificationsProvider).value ?? const <AppNotification>[])
        .where((n) => n.applicationId == applicationId && n.scheduledDate.isAfter(now))
        .toList();
  },
);

/// ViewModel of one tracked application: save changes, keep reminders in
/// step with the dates, and remove it from the tracker.
class ApplicationDetailsViewModel extends Notifier<void> {
  @override
  void build() {}

  Future<Result<void>> save(JobApplication updated) =>
      ref.read(applicationRepositoryProvider).updateApplication(updated);

  /// Schedules or cancels the interview and follow-up reminders and returns
  /// a short description of what happened.
  Future<String> syncReminders(JobApplication a) async =>
      (await ref.read(applicationRemindersProvider)(a)).describe();

  Future<Result<void>> delete(String applicationId) =>
      ref.read(applicationRepositoryProvider).deleteApplication(applicationId);
}

final applicationDetailsViewModelProvider = NotifierProvider<ApplicationDetailsViewModel, void>(
  ApplicationDetailsViewModel.new,
);
