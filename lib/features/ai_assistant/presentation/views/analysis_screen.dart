import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../ai/domain/ai_models.dart';
import '../../../ai/presentation/views/ai_consent_screen.dart';
import '../../../ai/presentation/widgets/ai_widgets.dart';
import '../../../ai/presentation/widgets/resume_revision_review.dart';
import '../viewmodels/assistant_view_models.dart';
import '../widgets/resume_picker.dart';

/// The 100-point resume analysis.
class AnalysisScreen extends ConsumerStatefulWidget {
  const AnalysisScreen({super.key});

  @override
  ConsumerState<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends ConsumerState<AnalysisScreen> {
  AnalysisViewModel get _vm => ref.read(analysisViewModelProvider.notifier);

  Future<void> _analyze() async {
    if (!await ensureAiConsent(context, ref) || !mounted) return;
    await _vm.analyze();
  }

  Future<void> _save(ResumeAnalysis a) async {
    final title = ref.read(analysisViewModelProvider).resume?.title ?? '';
    final r = await _vm.saveScore(a);
    if (!mounted) return;
    r.when(
      ok: (_) => showAppSnackBar(context, 'Score ${a.score} saved to "$title"'),
      err: (f) => showAppSnackBar(context, f.message, error: true),
    );
  }

  /// One AI request per tap, then a review; saves only what the user keeps.
  Future<void> _applySuggestions(ResumeAnalysis a) async {
    if (!await ensureAiConsent(context, ref) || !mounted) return;
    final out = await _vm.applySuggestions(a);
    if (!mounted) return;
    final revision = out.when<ResumeRevision?>(
      ok: (v) => v,
      err: (f) {
        showAppSnackBar(context, f.message, error: true);
        return null;
      },
    );
    if (revision == null) return;
    final kept = await showResumeRevisionReview(
      context,
      revision,
      isSample: ref.read(aiIsSampleProvider),
    );
    if (kept == null || !mounted) return;
    final saved = await _vm.keep(kept);
    if (!mounted) return;
    saved.when(
      ok: (s) =>
          showAppSnackBar(context, 'Changes saved to "${s.title}". Analyze again for a new score.'),
      err: (f) => showAppSnackBar(context, f.message, error: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSample = ref.watch(aiIsSampleProvider);
    final state = ref.watch(analysisViewModelProvider);
    final result = state.result;
    return Scaffold(
      appBar: AppBar(title: const Text('Resume analysis')),
      body: ListView(
        padding: AppSpacing.page,
        children: [
          ResumePicker(selectedId: state.resume?.resumeId, onChanged: _vm.select),
          AppSpacing.gapLg,
          FilledButton.icon(
            key: const Key('analyze_button'),
            onPressed: state.resume == null || result is AsyncLoading ? null : _analyze,
            icon: const Icon(Icons.insights_rounded),
            label: const Text('Analyze resume'),
          ),
          AppSpacing.gapLg,
          if (result != null)
            result.when(
              loading: () => const AiLoadingView(message: 'Analyzing your resume…'),
              error: (e, _) => ErrorView(error: e, onRetry: _analyze),
              data: (a) => _AnalysisView(
                analysis: a,
                isSample: isSample,
                onSave: () => _save(a),
                applying: state.applying,
                onApply: () => _applySuggestions(a),
              ),
            ),
        ],
      ),
    );
  }
}

class _AnalysisView extends StatelessWidget {
  const _AnalysisView({
    required this.analysis,
    required this.isSample,
    required this.onSave,
    required this.applying,
    required this.onApply,
  });

  final ResumeAnalysis analysis;
  final bool isSample;
  final VoidCallback onSave;
  final bool applying;
  final VoidCallback onApply;

  static const _max = {
    'Contact': 10,
    'Summary': 10,
    'Experience': 30,
    'Education': 15,
    'Skills': 15,
    'Extras': 10,
    'Writing': 10,
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            children: [
              if (isSample) const Align(alignment: Alignment.centerRight, child: SampleAiLabel()),
              ScoreGauge(key: const Key('analysis_score'), score: analysis.score, size: 140),
              AppSpacing.gapMd,
              Text(analysis.summary, textAlign: TextAlign.center),
              AppSpacing.gapLg,
              for (final e in analysis.sectionScores.entries)
                ScoreBar(label: e.key, value: e.value, max: _max[e.key] ?? 10),
            ],
          ),
        ),
        AppSpacing.gapMd,
        RecommendationList(
          title: 'Strengths',
          items: analysis.strengths,
          icon: Icons.check_circle_outline,
          color: AppColors.success,
        ),
        RecommendationList(
          title: 'Weaknesses',
          items: analysis.weaknesses,
          icon: Icons.error_outline,
          color: AppColors.error,
        ),
        RecommendationList(
          title: 'Recommendations',
          items: analysis.recommendations,
          icon: Icons.lightbulb_outline,
          color: AppColors.secondary,
        ),
        if (analysis.recommendations.isNotEmpty || analysis.weaknesses.isNotEmpty) ...[
          AppSpacing.gapSm,
          FilledButton.icon(
            key: const Key('apply_suggestions'),
            onPressed: applying ? null : onApply,
            icon: applying
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_fix_high_rounded),
            label: Text(applying ? 'Applying suggestions…' : 'Apply these suggestions'),
          ),
        ],
        AppSpacing.gapSm,
        OutlinedButton.icon(
          key: const Key('save_score'),
          onPressed: onSave,
          icon: const Icon(Icons.save_outlined),
          label: const Text('Save score to resume'),
        ),
      ],
    );
  }
}
