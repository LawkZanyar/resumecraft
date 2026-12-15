import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/domain/domain.dart';

/// A small count bubble for unread messages.
class UnreadBadge extends StatelessWidget {
  const UnreadBadge(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '$count unread',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: scheme.error, borderRadius: BorderRadius.circular(10)),
        child: Text(
          count > 99 ? '99+' : '$count',
          style: TextStyle(color: scheme.onError, fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// One message. Mine are on the right; shows time, "Read" and
/// "Waiting to sync" for messages written offline.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    required this.read,
    this.onLongPress,
  });

  final ChatMessage message;
  final bool mine;
  final bool read;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final bg = mine ? scheme.primary : scheme.surfaceContainerHighest;
    final fg = mine ? scheme.onPrimary : scheme.onSurface;
    final status = message.isPending
        ? 'Waiting to sync'
        : mine && read
        ? 'Read'
        : mine
        ? 'Sent'
        : null;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: GestureDetector(
          onLongPress: onLongPress,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            decoration: BoxDecoration(
              color: message.deleted ? bg.withValues(alpha: 0.5) : bg,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(mine ? 16 : 4),
                bottomRight: Radius.circular(mine ? 4 : 16),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.deleted ? 'Message deleted' : message.text,
                  style: text.bodyMedium?.copyWith(
                    color: fg,
                    fontStyle: message.deleted ? FontStyle.italic : null,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      Formatters.time(message.sentAt),
                      style: text.labelSmall?.copyWith(color: fg.withValues(alpha: 0.75)),
                    ),
                    if (status != null) ...[
                      const SizedBox(width: 6),
                      Icon(
                        message.isPending
                            ? Icons.schedule_rounded
                            : read
                            ? Icons.done_all_rounded
                            : Icons.done_rounded,
                        size: 14,
                        color: fg.withValues(alpha: 0.75),
                        semanticLabel: status,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A conversation in the list: the other person, the job, the last message.
class ConversationTile extends StatelessWidget {
  const ConversationTile({
    super.key,
    required this.conversation,
    required this.me,
    this.onTap,
    this.selected = false,
  });

  final Conversation conversation;
  final String me;
  final VoidCallback? onTap;

  /// Highlighted: open in the chat pane next to the list.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = conversation;
    final last = c.lastMessage;
    final unread = c.unreadFor(me);
    final text = Theme.of(context).textTheme;
    final title = c.titleFor(me);
    return ListTile(
      onTap: onTap,
      selected: selected,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      leading: CircleAvatar(child: Text(Formatters.initials(title))),
      title: Text(
        title.isEmpty ? 'Conversation' : title,
        style: unread > 0 ? text.titleSmall?.copyWith(fontWeight: FontWeight.w700) : null,
      ),
      subtitle: Text(
        [c.jobTitle, if (last != null) last.deleted ? 'Message deleted' : last.text].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (last != null) Text(Formatters.relative(last.sentAt), style: text.labelSmall),
          const SizedBox(height: 4),
          UnreadBadge(unread),
        ],
      ),
    );
  }
}
