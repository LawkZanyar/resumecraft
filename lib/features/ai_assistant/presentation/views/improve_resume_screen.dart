import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../ai/presentation/views/ai_consent_screen.dart';
import '../../../ai/presentation/widgets/ai_widgets.dart';
import '../viewmodels/assistant_view_models.dart';
import '../widgets/resume_picker.dart';

/// Rewrite, grammar correction and description generation, with review.
class ImproveResumeScreen extends ConsumerStatefulWidget {
  const ImproveResumeScreen({super.key});

  @override
  ConsumerState<ImproveResumeScreen> createState() => _ImproveResumeScreenState();
}

class _ImproveResumeScreenState extends ConsumerState<ImproveResumeScreen> {
  ImproveResumeViewModel get _vm => ref.read(improveResumeViewModelProvider.notifier);

  Future<void> _run(ImproveItem item, ImproveAction action) async {
    if (!await ensureAiConsent(context, ref) || !mounted) return;
    String? notes;
    if (action == ImproveAction.generate) {
      notes = await _askNotes(item);
      if (notes == null || notes.trim().isEmpty) return;
    }
    await _vm.run(item, action, notes: notes);
  }

  Future<String?> _askNotes(ImproveItem item) {
    final c = TextEditingController(text: item.text);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('What did you do in this role?'),
        content: TextField(
          controller: c,
          maxLines: 5,
          decoration: const InputDecoration(
            hintText: 'Rough notes are fine, e.g. "answered customer emails, made weekly reports"',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Generate')),
        ],
      ),
    );
  }

  Future<void> _accept(ImproveItem item, String text) async {
    final result = await _vm.accept(item, text);
    if (!mounted) return;
    result.when(
      ok: (_) => showAppSnackBar(context, 'Change saved to your resume'),
      err: (f) => showAppSnackBar(context, f.message, error: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSample = ref.watch(aiIsSampleProvider);
    final state = ref.watch(improveResumeViewModelProvider);
    final r = state.resume;
    return Scaffold(
      appBar: AppBar(title: const Text('Improve resume')),
      body: ListView(
        padding: AppSpacing.page,
        children: [
          ResumePicker(selectedId: r?.resumeId, onChanged: _vm.select),
          AppSpacing.gapLg,
          if (r != null)
            for (final item in improveItemsFor(r))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(item.label, style: Theme.of(context).textTheme.titleSmall),
                      AppSpacing.gapSm,
                      Text(
                        item.text.isEmpty ? 'Nothing written yet.' : item.text,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      AppSpacing.gapSm,
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          if (item.text.isNotEmpty) ...[
                            ActionChip(
                              key: Key('rewrite_${item.key}'),
                              avatar: const Icon(Icons.auto_fix_high_rounded, size: 18),
                              label: const Text('Rewrite'),
                              onPressed: () => _run(item, ImproveAction.rewrite),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.spellcheck_rounded, size: 18),
                              label: const Text('Fix grammar'),
                              onPressed: () => _run(item, ImproveAction.grammar),
                            ),
                          ],
                          if (item.isExperience)
                            ActionChip(
                              avatar: const Icon(Icons.edit_note_rounded, size: 18),
                              label: const Text('Generate from notes'),
                              onPressed: () => _run(item, ImproveAction.generate),
                            ),
                        ],
                      ),
                      if (state.results[item.key] case final res?)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.md),
                          child: res.when(
                            loading: () => const AiLoadingView(),
                            error: (e, _) => ErrorView(error: e),
                            data: (s) => SuggestionCard(
                              key: ValueKey(s.suggestion),
                              suggestion: s,
                              isSample: isSample,
                              onAccept: (t) => _accept(item, t),
                              onReject: () => _vm.reject(item),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
