import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../ai/presentation/views/ai_consent_screen.dart';
import '../../../ai/presentation/widgets/ai_widgets.dart';
import '../../../ai_assistant/presentation/viewmodels/assistant_view_models.dart';
import '../viewmodels/follow_up_view_model.dart';

/// AI-written follow-up message for a tracked application: review, edit,
/// then copy, email or save it to the notes.
Future<void> showFollowUpMessageSheet(
  BuildContext context,
  WidgetRef ref,
  JobApplication application, {
  required Future<void> Function(String message) onSaveToNotes,
}) async {
  if (!await ensureAiConsent(context, ref) || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _FollowUpSheet(application: application, onSaveToNotes: onSaveToNotes),
  );
}

class _FollowUpSheet extends ConsumerStatefulWidget {
  const _FollowUpSheet({required this.application, required this.onSaveToNotes});

  final JobApplication application;
  final Future<void> Function(String message) onSaveToNotes;

  @override
  ConsumerState<_FollowUpSheet> createState() => _FollowUpSheetState();
}

class _FollowUpSheetState extends ConsumerState<_FollowUpSheet> {
  String? _accepted;

  void _generate() {
    setState(() => _accepted = null);
    ref.read(followUpMessageViewModelProvider(widget.application).notifier).generate();
  }

  Future<void> _email(String message) async {
    final lines = message.split('\n');
    final subject = lines.first.startsWith('Subject:')
        ? lines.first.substring(8).trim()
        : 'Follow-up';
    final body = lines.first.startsWith('Subject:') ? lines.skip(1).join('\n').trim() : message;
    final uri = Uri(
      scheme: 'mailto',
      query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
    );
    if (!await launchUrl(uri) && mounted) {
      showAppSnackBar(context, 'No email app found. Use Copy instead.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSample = ref.watch(aiIsSampleProvider);
    final result = ref.watch(followUpMessageViewModelProvider(widget.application));
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Follow-up message', style: Theme.of(context).textTheme.titleLarge),
            AppSpacing.gapMd,
            if (_accepted != null) ...[
              SelectableText(_accepted!, key: const Key('follow_up_text')),
              AppSpacing.gapLg,
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton.icon(
                    key: const Key('follow_up_copy'),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: _accepted!));
                      if (context.mounted) showAppSnackBar(context, 'Message copied');
                    },
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Copy'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _email(_accepted!),
                    icon: const Icon(Icons.email_outlined),
                    label: const Text('Email'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await widget.onSaveToNotes(_accepted!);
                      if (context.mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.note_add_outlined),
                    label: const Text('Save to notes'),
                  ),
                ],
              ),
            ] else
              result.when(
                loading: () => const AiLoadingView(message: 'Writing a polite follow-up…'),
                error: (e, _) => ErrorView(error: e, onRetry: _generate),
                data: (s) => SuggestionCard(
                  suggestion: s,
                  isSample: isSample,
                  onAccept: (text) => setState(() => _accepted = text),
                  onReject: () => Navigator.pop(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
