import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../resume/presentation/viewmodels/resume_list_view_model.dart';
import 'home_widgets.dart';

/// Completion (rule-based) and latest AI score of the most recent resume.
class ResumeStatusRow extends ConsumerWidget {
  const ResumeStatusRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final latest = ref.watch(latestResumeProvider).value;
    final completion = ref.watch(latestCompletionProvider).value;
    final small = Theme.of(context).textTheme.bodySmall;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ProgressCard(
              key: const Key('home_completion'),
              title: 'Resume completion',
              value: completion?.percent,
              icon: Icons.task_alt_rounded,
              onTap: () => context.push(
                latest == null ? Routes.resumeNew : Routes.resumeEdit(latest.resumeId),
              ),
              footer: Text(
                latest == null
                    ? 'Create your first resume'
                    : completion!.missing.isEmpty
                    ? 'All key sections done'
                    : 'Next: ${completion.missing.first}',
                textAlign: TextAlign.center,
                style: small,
              ),
            ),
          ),
          AppSpacing.gapMd,
          Expanded(
            child: ProgressCard(
              key: const Key('home_score'),
              title: 'Resume score',
              value: latest?.aiScore,
              icon: Icons.insights_rounded,
              onTap: () => context.push(Routes.analysis),
              footer: Text(
                latest?.aiScore == null ? 'Run an AI analysis' : 'From your latest analysis',
                textAlign: TextAlign.center,
                style: small,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
