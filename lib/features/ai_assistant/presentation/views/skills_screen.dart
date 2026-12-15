import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../ai/domain/ai_models.dart';
import '../../../ai/presentation/views/ai_consent_screen.dart';
import '../../../ai/presentation/widgets/ai_widgets.dart';
import '../viewmodels/assistant_view_models.dart';
import '../widgets/resume_picker.dart';

/// Skills that the user's own experience text supports.
class SkillsScreen extends ConsumerStatefulWidget {
  const SkillsScreen({super.key});

  @override
  ConsumerState<SkillsScreen> createState() => _SkillsScreenState();
}

class _SkillsScreenState extends ConsumerState<SkillsScreen> {
  SkillsViewModel get _vm => ref.read(skillsViewModelProvider.notifier);

  Future<void> _suggest() async {
    if (!await ensureAiConsent(context, ref) || !mounted) return;
    await _vm.suggest();
  }

  Future<void> _add(SkillSuggestion s) async {
    final title = ref.read(skillsViewModelProvider).resume?.title ?? '';
    final result = await _vm.add(s);
    if (!mounted) return;
    result.isOk
        ? showAppSnackBar(context, '"${s.skill}" added to $title')
        : showAppSnackBar(context, 'Could not add the skill.', error: true);
  }

  @override
  Widget build(BuildContext context) {
    final isSample = ref.watch(aiIsSampleProvider);
    final state = ref.watch(skillsViewModelProvider);
    final result = state.result;
    return Scaffold(
      appBar: AppBar(title: const Text('Skill recommendations')),
      body: ListView(
        padding: AppSpacing.page,
        children: [
          ResumePicker(selectedId: state.resume?.resumeId, onChanged: _vm.select),
          AppSpacing.gapLg,
          FilledButton.icon(
            key: const Key('suggest_skills_button'),
            onPressed: state.resume == null || result is AsyncLoading ? null : _suggest,
            icon: const Icon(Icons.psychology_alt_outlined),
            label: const Text('Suggest skills'),
          ),
          AppSpacing.gapLg,
          if (result != null)
            result.when(
              loading: () => const AiLoadingView(message: 'Reading your experience…'),
              error: (e, _) => ErrorView(error: e, onRetry: _suggest),
              data: (list) => list.isEmpty
                  ? const EmptyView(
                      icon: Icons.check_circle_outline,
                      title: 'No new skills found',
                      message:
                          'Your skills already cover what your experience describes. '
                          'Add more detail to your experience to get more suggestions.',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isSample)
                          const Align(alignment: Alignment.centerRight, child: SampleAiLabel()),
                        AppSpacing.gapSm,
                        for (final s in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: AppCard(
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.skill,
                                          style: Theme.of(context).textTheme.titleSmall,
                                        ),
                                        Text(
                                          'Because you wrote: "${s.evidence}"',
                                          style: Theme.of(context).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  state.added.contains(s.skill)
                                      ? const Icon(Icons.check_rounded)
                                      : TextButton(
                                          onPressed: () => _add(s),
                                          child: const Text('Add'),
                                        ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}
