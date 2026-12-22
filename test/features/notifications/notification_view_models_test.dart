import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/core/providers/core_providers.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/notifications/data/notification_providers.dart';
import 'package:resumecraft/features/notifications/data/notification_service.dart';
import 'package:resumecraft/features/notifications/presentation/viewmodels/notification_view_models.dart';
import 'package:resumecraft/shared/data/fakes/fake_notification_repository.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

void main() {
  final now = DateTime(2026, 11, 15, 10);
  late RecordingNotificationService local;
  late ProviderContainer c;

  setUp(() async {
    c = ProviderContainer(
      overrides: [
        ...await baseOverrides(),
        notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);
    local = c.read(notificationServiceProvider) as RecordingNotificationService;
    c.listen(currentUserIdProvider, (_, _) {});
  });

  test('settings: switches are saved and the test reminder comes in a minute', () async {
    expect(
      await c.read(notificationSettingsViewModelProvider.notifier).sendTestReminder(),
      isNull,
      reason: 'nobody is signed in',
    );
    await signInSample(c);
    await Future<void>.delayed(Duration.zero);
    final vm = c.read(notificationSettingsViewModelProvider.notifier);
    await vm.update(c.read(notificationSettingsViewModelProvider).copyWith(reminderLeadHours: 3));
    expect(c.read(notificationSettingsViewModelProvider).reminderLeadHours, 3);
    expect(await vm.sendTestReminder(), ScheduleOutcome.scheduled);
    expect(local.scheduled.values.single.$2, now.add(const Duration(minutes: 1)));
  });

  test('reminders: lists them and cancels an upcoming one', () async {
    await signInSample(c);
    c.listen(remindersViewModelProvider, (_, _) {});
    final scheduler = c.read(reminderSchedulerProvider);
    await scheduler.schedule(
      AppNotification(
        notificationId: 'soon',
        userId: 'sample-user',
        title: 'Interview tomorrow',
        message: 'Sample',
        scheduledDate: now.add(const Duration(hours: 5)),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(c.read(remindersViewModelProvider).value, hasLength(1));
    await c.read(remindersViewModelProvider.notifier).cancel('soon');
    await Future<void>.delayed(Duration.zero);
    expect(local.scheduled, isEmpty);
    expect(c.read(remindersViewModelProvider).value, isEmpty);
  });
}
