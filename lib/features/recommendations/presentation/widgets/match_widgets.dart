import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/labels.dart';
import '../../../ai/domain/ai_models.dart';
import '../../../ai_assistant/presentation/viewmodels/assistant_view_models.dart';
import '../../domain/job_matcher.dart';
import '../viewmodels/recommendations_view_model.dart';

/// Matched skills (filled) and missing skills (outlined) as chips.
class SkillChips extends StatelessWidget {
  const SkillChips({super.key, required this.matched, required this.missing, this.max = 6});

  final List<String> matched;
  final List<String> missing;
  final int max;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget chip(String s, bool has) => Semantics(
      label: has ? 'You have $s' : 'Missing $s',
      child: Chip(
        visualDensity: VisualDensity.compact,
        avatar: Icon(has ? Icons.check_rounded : Icons.add_rounded, size: 16),
        label: Text(s),
        backgroundColor: has ? scheme.secondaryContainer : null,
        side: has ? BorderSide.none : BorderSide(color: scheme.outline),
      ),
    );
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final s in matched.take(max)) chip(s, true),
        for (final s in missing.take(max)) chip(s, false),
      ],
    );
  }
}

/// One recommended job: match %, matched/missing skills and, for the top 3,
/// the AI's "why this fits you" and "what to learn next".
class MatchCard extends StatelessWidget {
  const MatchCard({super.key, required this.match, this.explanation, this.isSample = false});

  final JobMatch match;
  final MatchExplanation? explanation;
  final bool isSample;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final j = match.job;
    final e = explanation;
    return AppCard(
      key: Key('match_${j.jobId}'),
      onTap: () => context.push(Routes.jobDetails(j.jobId)),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(j.title, style: text.titleSmall),
                    Text('${j.company} · ${j.location}', style: text.bodySmall),
                  ],
                ),
              ),
              Pill(
                text: '${match.score}% match',
                color: AppColors.scoreColor(match.score),
                icon: Icons.auto_graph_rounded,
              ),
            ],
          ),
          AppSpacing.gapSm,
          SkillChips(matched: match.matched, missing: match.missing),
          if (e != null) ...[
            AppSpacing.gapSm,
            Text('Why this fits you', style: text.labelLarge),
            Text(e.why, style: text.bodySmall),
            if (e.learnNext.isNotEmpty) ...[
              AppSpacing.gapXs,
              Text('What to learn next', style: text.labelLarge),
              Text(e.learnNext, style: text.bodySmall),
            ],
            if (e.flags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Check: ${e.flags.map((f) => f.text).join(', ')} is not in your resume.',
                  style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (isSample)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: SampleBadge(text: 'Sample AI'),
              ),
          ],
        ],
      ),
    );
  }
}

/// "Recommended for you": the top matches, for Home and the Jobs tab.
class RecommendedJobsSection extends ConsumerWidget {
  const RecommendedJobsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = watchJobMatches(ref, limit: explainedCount);
    final explained = ref.watch(recommendationsViewModelProvider).items;
    final isSample = ref.watch(aiIsSampleProvider);
    return Column(
      key: const Key('recommended_section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Recommended for you',
          action: TextButton(
            onPressed: () => context.push(Routes.recommendedJobs),
            child: const Text('See all'),
          ),
        ),
        top.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) =>
              const AppCard(child: Text('Recommendations are not available right now.')),
          data: (list) => list.isEmpty
              ? const AppCard(
                  child: Text('Add skills to a resume and we will match you with open jobs.'),
                )
              : Column(
                  children: [
                    for (final m in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: MatchCard(
                          match: m,
                          explanation: explained[m.job.jobId],
                          isSample: isSample,
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
