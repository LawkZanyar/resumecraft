import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../ai/domain/ai_models.dart';
import '../../../ai/presentation/views/ai_consent_screen.dart';
import '../../../ai/presentation/widgets/ai_widgets.dart';
import '../../../jobs/presentation/viewmodels/job_details_view_model.dart';
import '../viewmodels/assistant_view_models.dart';
import '../viewmodels/compatibility_view_model.dart';
import '../widgets/resume_picker.dart';

/// Compares one of the user's resumes with a job.
class CompatibilityScreen extends ConsumerStatefulWidget {
  const CompatibilityScreen({super.key, required this.jobId});

  final String jobId;

  @override
  ConsumerState<CompatibilityScreen> createState() => _CompatibilityScreenState();
}

class _CompatibilityScreenState extends ConsumerState<CompatibilityScreen> {
  CompatibilityViewModel get _vm => ref.read(compatibilityViewModelProvider.notifier);

  Future<void> _check(Job job) async {
    if (!await ensureAiConsent(context, ref) || !mounted) return;
    await _vm.check(job);
  }

  Future<void> _saveToTracker(Job job, CompatibilityResult c) async {
    final r = await _vm.saveToTracker(job, c);
    if (!mounted) return;
    showAppSnackBar(
      context,
      r.isOk ? 'Match score ${c.score} saved to your tracker' : 'Could not update the tracker',
      error: !r.isOk,
    );
  }

  @override
  Widget build(BuildContext context) {
    final job = ref.watch(jobByIdProvider(widget.jobId));
    final isSample = ref.watch(aiIsSampleProvider);
    final st = ref.watch(compatibilityViewModelProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Job compatibility')),
      body: AsyncValueView<Job>(
        value: job,
        data: (j) => ListView(
          padding: AppSpacing.page,
          children: [
            Text(j.title, style: Theme.of(context).textTheme.titleLarge),
            Text(j.company),
            AppSpacing.gapLg,
            ResumePicker(
              selectedId: st.resume?.resumeId,
              label: 'Compare with',
              onChanged: _vm.select,
            ),
            AppSpacing.gapLg,
            PrimaryButton(
              key: const Key('check_compatibility'),
              label: 'Check compatibility',
              icon: Icons.fact_check_outlined,
              loading: st.result is AsyncLoading,
              onPressed: st.resume == null ? null : () => _check(j),
            ),
            AppSpacing.gapLg,
            if (st.result != null)
              st.result!.when(
                loading: () => const AiLoadingView(message: 'Comparing your resume with the job…'),
                error: (e, _) => ErrorView(error: e, onRetry: () => _check(j)),
                data: (c) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      child: Column(
                        children: [
                          if (isSample)
                            const Align(alignment: Alignment.centerRight, child: SampleAiLabel()),
                          ScoreGauge(
                            key: const Key('compatibility_score'),
                            score: c.score,
                            size: 130,
                            label: 'Match',
                          ),
                          AppSpacing.gapMd,
                          Text(c.summary, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                    _SkillGroup(
                      title: 'You already show',
                      skills: c.matchedSkills,
                      color: AppColors.success,
                      icon: Icons.check_circle_outline,
                    ),
                    _SkillGroup(
                      title: 'Missing from your resume',
                      skills: c.missingSkills,
                      color: AppColors.warning,
                      icon: Icons.radio_button_unchecked,
                    ),
                    RecommendationList(
                      title: 'How to improve',
                      items: c.tips,
                      icon: Icons.trending_up_rounded,
                      color: AppColors.secondary,
                    ),
                    Text(
                      'Missing skills come only from the job listing. Add a skill to your resume only '
                      'once you can show real evidence of it.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    AppSpacing.gapLg,
                    OutlinedButton.icon(
                      key: const Key('save_match_to_tracker'),
                      onPressed: st.saving ? null : () => _saveToTracker(j, c),
                      icon: const Icon(Icons.playlist_add_check_rounded),
                      label: const Text('Save score to tracker'),
                    ),
                    TextButton(
                      onPressed: () => context.push(Routes.resumeEdit(st.resume!.resumeId)),
                      child: const Text('Edit this resume'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SkillGroup extends StatelessWidget {
  const _SkillGroup({
    required this.title,
    required this.skills,
    required this.color,
    required this.icon,
  });

  final String title;
  final List<String> skills;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    if (skills.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            AppSpacing.gapSm,
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in skills)
                  Chip(
                    avatar: Icon(icon, size: 16, color: color),
                    label: Text(s),
                    side: BorderSide(color: color.withValues(alpha: 0.5)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
