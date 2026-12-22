import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';

/// Long-press menu on a chat message: copy it, or delete it when it is mine.
/// [onDelete] returns an error message, or null on success.
Future<void> showMessageActions(
  BuildContext context, {
  required ChatMessage message,
  required bool mine,
  required Future<String?> Function() onDelete,
}) async {
  // A short vibration; the menu opens without waiting for it.
  HapticFeedback.selectionClick().ignore();
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            key: const Key('message_copy'),
            leading: const Icon(Icons.copy_rounded),
            title: const Text('Copy'),
            onTap: () => Navigator.pop(sheet, 'copy'),
          ),
          if (mine)
            ListTile(
              key: const Key('message_delete'),
              leading: Icon(Icons.delete_outline_rounded, color: Theme.of(sheet).colorScheme.error),
              title: const Text('Delete message'),
              onTap: () => Navigator.pop(sheet, 'delete'),
            ),
        ],
      ),
    ),
  );
  if (!context.mounted || action == null) return;
  if (action == 'copy') {
    Clipboard.setData(ClipboardData(text: message.text)).ignore();
    showAppSnackBar(context, 'Message copied');
    return;
  }
  final sure = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Delete this message?'),
      content: const Text('It will show as "Message deleted" for both of you.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
      ],
    ),
  );
  if (sure != true) return;
  final error = await onDelete();
  if (context.mounted && error != null) showAppSnackBar(context, error, error: true);
}
