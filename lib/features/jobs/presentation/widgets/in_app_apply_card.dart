import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../shared/domain/domain.dart';
import '../../../applications/presentation/viewmodels/apply_view_model.dart';
import '../../../applications/presentation/widgets/application_widgets.dart';
import '../../../applications/presentation/widgets/apply_sheet.dart';
import '../../../auth/data/account_providers.dart';
import '../../../chat/presentation/widgets/start_chat_button.dart';

/// On an employer's post: apply with one of your resumes (or see the
/// application you sent) and message the employer.
class InAppApplyCard extends ConsumerWidget {
  const InAppApplyCard({super.key, required this.job});

  final Job job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(myApplicationForJobProvider(job.jobId));
    final me = ref.watch(currentUserIdProvider) ?? '';
    final name = ref.watch(currentProfileProvider).value?.fullName ?? '';
    final applied = mine != null && mine.isInApp;
    return AppCard(
      key: const Key('in_app_apply'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (applied) ...[
            Row(
              children: [
                const Icon(Icons.check_circle_outline_rounded),
                AppSpacing.gapSm,
                Expanded(
                  child: Text(
                    'You applied on ${Formatters.date(mine.applicationDate ?? mine.createdAt)}',
                  ),
                ),
                StatusPill(mine.status),
              ],
            ),
            AppSpacing.gapSm,
            OutlinedButton(
              onPressed: () => context.push(Routes.applicationDetails(mine.applicationId)),
              child: const Text('Open my application'),
            ),
          ] else if (!job.isOpen)
            const Text('This job is closed and no longer accepts applications.')
          else
            FilledButton.icon(
              key: const Key('apply_in_app'),
              onPressed: () => showApplySheet(context, job),
              icon: const Icon(Icons.send_rounded),
              label: const Text('Apply with my resume'),
            ),
          AppSpacing.gapSm,
          StartChatButton(
            job: job,
            seekerId: me,
            seekerName: name,
            applicationId: mine?.applicationId,
            label: 'Message the employer',
          ),
        ],
      ),
    );
  }
}
