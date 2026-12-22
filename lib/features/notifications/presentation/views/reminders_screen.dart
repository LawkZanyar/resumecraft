import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/labels.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../viewmodels/notification_view_models.dart';

/// All stored reminders: upcoming first, then past ones.
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(remindersViewModelProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      body: AsyncValueView<List<AppNotification>>(
        value: items,
        onRetry: () => ref.read(remindersViewModelProvider.notifier).retry(),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyView(
              icon: Icons.notifications_none_rounded,
              title: 'No reminders yet',
              message: 'Add an interview or follow-up date to a tracked job to get a reminder.',
            );
          }
          final now = DateTime.now();
          final upcoming = list.where((n) => n.scheduledDate.isAfter(now)).toList();
          final past = list.where((n) => !n.scheduledDate.isAfter(now)).toList().reversed.toList();
          Widget tile(AppNotification n, {required bool future}) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: AppCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(switch (n.type) {
                  NotificationType.interview => Icons.event_available_rounded,
                  NotificationType.followUp => Icons.mark_email_unread_outlined,
                  NotificationType.deadline => Icons.flag_outlined,
                  NotificationType.general => Icons.notifications_outlined,
                }),
                title: Text(n.title),
                subtitle: Text('${n.message}\n${Formatters.dateTime(n.scheduledDate)}'),
                isThreeLine: true,
                trailing: future
                    ? IconButton(
                        tooltip: 'Cancel reminder',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () =>
                            ref.read(remindersViewModelProvider.notifier).cancel(n.notificationId),
                      )
                    : n.isRead
                    ? null
                    : Pill(text: 'New', color: Theme.of(context).colorScheme.secondary),
                onTap: future || n.isRead
                    ? null
                    : () =>
                          ref.read(remindersViewModelProvider.notifier).markRead(n.notificationId),
              ),
            ),
          );
          return ListView(
            padding: AppSpacing.page,
            children: [
              if (upcoming.isNotEmpty) const SectionHeader('Upcoming'),
              for (final n in upcoming) tile(n, future: true),
              if (past.isNotEmpty) const SectionHeader('Earlier'),
              for (final n in past) tile(n, future: false),
            ],
          );
        },
      ),
    );
  }
}
