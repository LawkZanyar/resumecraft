import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/core/providers/core_providers.dart';
import 'package:resumecraft/features/notifications/data/notification_prefs.dart';
import 'package:resumecraft/features/notifications/data/notification_providers.dart';
import 'package:resumecraft/features/notifications/data/notification_service.dart';
import 'package:resumecraft/shared/data/fakes/fake_notification_repository.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

void main() {
  final now = DateTime(2026, 11, 15, 10);
  late RecordingNotificationService local;
  late FakeNotificationRepository repo;
  late ProviderContainer c;

  setUp(() async {
    repo = FakeNotificationRepository();
    final base = await baseOverrides();
    c = ProviderContainer(
      overrides: [
        ...base,
        notificationRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);
    local = c.read(notificationServiceProvider) as RecordingNotificationService;
    await signInSample(c);
  });

  AppNotification reminder(
    String id, {
    DateTime? at,
    NotificationType type = NotificationType.interview,
  }) => AppNotification(
    notificationId: id,
    userId: 'sample-user',
    title: 'Interview tomorrow',
    message: 'UI/UX Designer at Northwind Studio (Sample)',
    scheduledDate: at ?? now.add(const Duration(hours: 5)),
    type: type,
    applicationId: 'app-1',
  );

  test('schedules a local notification and stores the record', () async {
    final out = await c.read(reminderSchedulerProvider).schedule(reminder('r1'));
    expect(out, ScheduleOutcome.scheduled);
    expect(local.scheduled[localIdFor('r1')]?.$2, now.add(const Duration(hours: 5)));
    expect(await repo.watchNotifications('sample-user').first, hasLength(1));
  });

  test('respects settings, past dates and denied permission', () async {
    final s = c.read(reminderSchedulerProvider);
    await c
        .read(notificationPrefsProvider.notifier)
        .update(c.read(notificationPrefsProvider).copyWith(interviewReminders: false));
    expect(await s.schedule(reminder('a')), ScheduleOutcome.disabledInSettings);
    expect(
      await s.schedule(
        reminder(
          'b',
          at: now.subtract(const Duration(minutes: 1)),
          type: NotificationType.followUp,
        ),
      ),
      ScheduleOutcome.inPast,
    );
    local.permission = false;
    expect(
      await s.schedule(reminder('c', type: NotificationType.followUp)),
      ScheduleOutcome.permissionDenied,
    );
    expect(local.scheduled, isEmpty);
  });

  test('cancel by application, reschedule after restart, delete all', () async {
    final s = c.read(reminderSchedulerProvider);
    await s.schedule(reminder('r1'));
    await s.schedule(reminder('r2', type: NotificationType.followUp));
    local.scheduled.clear(); // e.g. app data restored on a new install
    expect(await s.rescheduleUpcoming('sample-user'), 2);
    expect(local.scheduled, hasLength(2));
    await s.cancelForApplication('app-1');
    expect(local.scheduled, isEmpty);
    expect(await repo.watchNotifications('sample-user').first, isEmpty);
    await s.schedule(reminder('r3'));
    await s.deleteAll('sample-user');
    expect(local.scheduled, isEmpty);
  });

  test('local ids are stable and positive', () {
    expect(localIdFor('abc'), localIdFor('abc'));
    expect(localIdFor('abc'), greaterThanOrEqualTo(0));
  });
}
