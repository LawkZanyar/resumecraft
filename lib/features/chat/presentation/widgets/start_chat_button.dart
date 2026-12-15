import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../viewmodels/chat_view_models.dart';

/// Opens (or creates) the chat about [job] between [seekerId] and the
/// employer who posted it. Teammates place this button on job pages and
/// applications; it is hidden for jobs not posted in the app.
class StartChatButton extends ConsumerStatefulWidget {
  const StartChatButton({
    super.key,
    required this.job,
    required this.seekerId,
    required this.seekerName,
    this.applicationId,
    this.label = 'Message',
  });

  final Job job;
  final String seekerId;
  final String seekerName;
  final String? applicationId;
  final String label;

  @override
  ConsumerState<StartChatButton> createState() => _StartChatButtonState();
}

class _StartChatButtonState extends ConsumerState<StartChatButton> {
  bool _busy = false;

  Future<void> _open() async {
    setState(() => _busy = true);
    final r = await ref
        .read(startChatViewModelProvider.notifier)
        .start(
          job: widget.job,
          seekerId: widget.seekerId,
          seekerName: widget.seekerName,
          applicationId: widget.applicationId,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    r.when(
      ok: (id) {
        // A snack bar from the previous page could still be tapped over the
        // chat and open a page inside a tab; hide it first.
        ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
        context.push(Routes.chat(id));
      },
      err: (f) => showAppSnackBar(context, f.message, error: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.job.isEmployerPost) return const SizedBox.shrink();
    return OutlinedButton.icon(
      key: const Key('start_chat'),
      onPressed: _busy ? null : _open,
      icon: _busy
          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.chat_bubble_outline_rounded),
      label: Text(widget.label),
    );
  }
}
