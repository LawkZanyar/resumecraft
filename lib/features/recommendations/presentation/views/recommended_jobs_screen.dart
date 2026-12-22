import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../ai/presentation/views/ai_consent_screen.dart';
import '../../../ai_assistant/presentation/viewmodels/assistant_view_models.dart';
import '../../../resume/presentation/viewmodels/resume_list_view_model.dart';
import '../../domain/job_matcher.dart';
import '../viewmodels/recommendations_view_model.dart';
import '../widgets/match_widgets.dart';

/// All recommended jobs for one resume, best match first. The match is
/// rule-based; the AI only explains the top 3, once a day per resume.
class RecommendedJobsScreen extends ConsumerWidget {
  const RecommendedJobsScreen({super.key});

  Future<void> _explain(BuildContext context, WidgetRef ref, List<JobMatch> top) async {
    if (!await ensureAiConsent(context, ref) || !context.mounted) return;
    await ref.read(recommendationsViewModelProvider.notifier).explainTop(top);
    final error = ref.read(recommendationsViewModelProvider).error;
    if (error != null && context.mounted) showAppSnackBar(context, error, error: true);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resumes = ref.watch(userResumesProvider).value ?? const <Resume>[];
    final resume = ref.watch(recommendationResumeProvider);
    final matches = watchJobMatches(ref);
    final ai = ref.watch(recommendationsViewModelProvider);
    final isSample = ref.watch(aiIsSampleProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Recommended for you')),
      body: resumes.isEmpty
          ? const EmptyView(
              icon: Icons.description_outlined,
              title: 'Create a resume first',
              message: 'Jobs are matched to the skills in your resume.',
            )
          : AsyncValueView(
              value: matches,
              onRetry: () => ref.invalidate(recommendationListingsProvider),
              data: (list) => ListView(
                padding: AppSpacing.page,
                children: [
                  DropdownButtonFormField<String>(
                    key: const Key('recommend_resume'),
                    initialValue: resume?.resumeId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Match with resume'),
                    items: [
                      for (final r in resumes)
                        DropdownMenuItem(
                          value: r.resumeId,
                          child: Text(r.title, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (id) => ref.read(recommendationResumeIdProvider.notifier).select(id),
                  ),
                  AppSpacing.gapSm,
                  Text(
                    'The match % compares your skills with each job: required skills count most, '
                    'nice-to-have skills less, and the same job title or city adds a little.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  AppSpacing.gapMd,
                  if (list.isNotEmpty && ai.items.isEmpty)
                    FilledButton.tonalIcon(
                      key: const Key('explain_top'),
                      onPressed: ai.loading ? null : () => _explain(context, ref, list),
                      icon: ai.loading
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.auto_awesome),
                      label: const Text('Why do the top 3 fit me? (AI)'),
                    ),
                  AppSpacing.gapMd,
                  if (list.isEmpty)
                    const AppCard(
                      child: Text(
                        'No open job shares a skill with this resume yet. Add your skills to the '
                        'resume, or look at all jobs.',
                      ),
                    ),
                  for (final m in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: MatchCard(
                        match: m,
                        explanation: ai.items[m.job.jobId],
                        isSample: isSample,
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
