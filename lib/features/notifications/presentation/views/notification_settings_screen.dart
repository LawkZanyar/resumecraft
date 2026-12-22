import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../data/notification_providers.dart';
import '../viewmodels/notification_view_models.dart';

class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  Future<void> _testReminder(BuildContext context, WidgetRef ref) async {
    final outcome = await ref
        .read(notificationSettingsViewModelProvider.notifier)
        .sendTestReminder();
    if (outcome == null) return;
    if (!context.mounted) return;
    showAppSnackBar(context, switch (outcome) {
      ScheduleOutcome.scheduled => 'A test reminder will arrive in about a minute.',
      ScheduleOutcome.permissionDenied =>
        'Notifications are blocked. Allow them in Settings → Apps → ResumeCraft AI.',
      _ => 'The test reminder could not be scheduled.',
    }, error: outcome != ScheduleOutcome.scheduled);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(notificationSettingsViewModelProvider);
    final controller = ref.read(notificationSettingsViewModelProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: ListView(
        padding: AppSpacing.page,
        children: [
          const SectionHeader('Reminders'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Interview reminders'),
                  subtitle: const Text('Before a scheduled interview'),
                  value: prefs.interviewReminders,
                  onChanged: (v) => controller.update(prefs.copyWith(interviewReminders: v)),
                ),
                SwitchListTile(
                  title: const Text('Follow-up reminders'),
                  subtitle: const Text('When it is time to follow up'),
                  value: prefs.followUpReminders,
                  onChanged: (v) => controller.update(prefs.copyWith(followUpReminders: v)),
                ),
                SwitchListTile(
                  title: const Text('Deadline reminders'),
                  value: prefs.deadlineReminders,
                  onChanged: (v) => controller.update(prefs.copyWith(deadlineReminders: v)),
                ),
              ],
            ),
          ),
          const SectionHeader('Interview reminder timing'),
          AppCard(
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 1, label: Text('1 h')),
                ButtonSegment(value: 3, label: Text('3 h')),
                ButtonSegment(value: 24, label: Text('1 day')),
              ],
              selected: {prefs.reminderLeadHours},
              onSelectionChanged: (s) =>
                  controller.update(prefs.copyWith(reminderLeadHours: s.first)),
            ),
          ),
          const SectionHeader('Your reminders'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.notifications_active_outlined),
                  title: const Text('View scheduled reminders'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(Routes.reminders),
                ),
                ListTile(
                  key: const Key('test_reminder'),
                  leading: const Icon(Icons.timer_outlined),
                  title: const Text('Send a test reminder in 1 minute'),
                  onTap: () => _testReminder(context, ref),
                ),
              ],
            ),
          ),
          AppSpacing.gapMd,
          Text(
            'Reminders are scheduled on this phone and keep working after a restart. In battery '
            'saving mode Android may deliver them a few minutes late.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
