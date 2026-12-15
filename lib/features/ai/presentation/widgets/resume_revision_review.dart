import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../shared/domain/domain.dart';
import '../../domain/ai_models.dart';
import 'ai_widgets.dart';

/// Opens the before/after review of an AI [revision]. Returns the resume
/// with the changes the user kept, or null for "Undo". Saves nothing itself.
Future<Resume?> showResumeRevisionReview(
  BuildContext context,
  ResumeRevision revision, {
  required bool isSample,
}) => Navigator.of(context).push<Resume>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ResumeRevisionReview(revision: revision, isSample: isSample),
  ),
);

/// Review of every changed field. Fields with details that were not in the
/// resume start switched off and are highlighted.
class ResumeRevisionReview extends StatefulWidget {
  const ResumeRevisionReview({super.key, required this.revision, required this.isSample});

  final ResumeRevision revision;
  final bool isSample;

  @override
  State<ResumeRevisionReview> createState() => _ResumeRevisionReviewState();
}

class _ResumeRevisionReviewState extends State<ResumeRevisionReview> {
  late final List<RevisedField> _changes = widget.revision.changes;
  late final Set<String> _keep = {
    for (final c in _changes)
      if (c.change.flags.isEmpty) c.key,
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Review changes')),
      body: ListView(
        padding: AppSpacing.page,
        children: [
          if (widget.isSample)
            const Align(alignment: Alignment.centerRight, child: SampleAiLabel()),
          Text(
            _changes.isEmpty
                ? 'The AI did not change anything in this resume.'
                : 'The AI changed ${_changes.length} '
                      '${_changes.length == 1 ? 'part' : 'parts'} of your resume. Choose what '
                      'to keep. Fill in anything in [brackets] yourself. Nothing is saved until '
                      'you tap "Keep changes".',
            style: text.bodyMedium,
          ),
          AppSpacing.gapMd,
          for (final c in _changes)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _ChangeCard(
                field: c,
                kept: _keep.contains(c.key),
                onChanged: (v) => setState(() => v ? _keep.add(c.key) : _keep.remove(c.key)),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('revision_undo'),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.undo_rounded),
                  label: const Text('Undo'),
                ),
              ),
              AppSpacing.gapMd,
              Expanded(
                child: FilledButton.icon(
                  key: const Key('revision_keep'),
                  onPressed: _keep.isEmpty
                      ? null
                      : () => Navigator.pop(context, widget.revision.apply(_keep)),
                  icon: const Icon(Icons.check_rounded),
                  label: Text('Keep changes (${_keep.length})'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChangeCard extends StatelessWidget {
  const _ChangeCard({required this.field, required this.kept, required this.onChanged});

  final RevisedField field;
  final bool kept;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final s = field.change;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            key: Key('revision_keep_${field.key}'),
            contentPadding: EdgeInsets.zero,
            title: Text(field.label, style: text.titleSmall),
            subtitle: Text(kept ? 'Keep this change' : 'Keep my original'),
            value: kept,
            onChanged: onChanged,
          ),
          Text('Before', style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
          Text(
            s.original.isEmpty ? '(empty)' : s.original,
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          AppSpacing.gapMd,
          Text('After', style: text.labelMedium?.copyWith(color: scheme.tertiary)),
          Text.rich(
            TextSpan(children: highlightFlags(s.suggestion, s.flags)),
            style: text.bodyMedium,
          ),
          if (s.flags.isNotEmpty) ...[
            AppSpacing.gapMd,
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Check these details: they were not in your resume',
                    style: text.labelLarge?.copyWith(color: AppColors.warning),
                  ),
                  for (final f in s.flags) Text('• "${f.text}": ${f.reason}'),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Splits [text] so every flagged detail is shown highlighted.
List<TextSpan> highlightFlags(String text, List<FabricationFlag> flags) {
  final words = [
    for (final f in flags)
      if (f.text.trim().isNotEmpty) RegExp.escape(f.text),
  ];
  if (words.isEmpty) return [TextSpan(text: text)];
  final mark = TextStyle(
    backgroundColor: AppColors.warning.withValues(alpha: 0.3),
    fontWeight: FontWeight.w600,
  );
  final spans = <TextSpan>[];
  var last = 0;
  for (final m in RegExp(words.join('|'), caseSensitive: false).allMatches(text)) {
    if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
    spans.add(TextSpan(text: m[0], style: mark));
    last = m.end;
  }
  if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
  return spans;
}
