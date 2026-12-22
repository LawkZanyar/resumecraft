import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../viewmodels/chat_view_models.dart';
import '../widgets/chat_widgets.dart';
import '../widgets/message_actions.dart';

/// One realtime chat between a job seeker and an employer about a job.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.conversationId, this.embedded = false});

  final String conversationId;

  /// Shown next to the conversation list (wide screens): no back button.
  final bool embedded;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;

  ChatViewModel get _vm => ref.read(chatViewModelProvider(widget.conversationId).notifier);

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text;
    if (text.trim().isEmpty || _sending) return;
    setState(() => _sending = true);
    _input.clear();
    final error = await _vm.send(text);
    if (!mounted) return;
    setState(() => _sending = false);
    if (error != null) {
      _input.text = text;
      showAppSnackBar(context, error, error: true);
    }
  }

  void _scrollToEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: AppSpacing.animFast,
        curve: Curves.easeOut,
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    final provider = chatViewModelProvider(widget.conversationId);
    final state = ref.watch(provider);
    // New messages: mark them read while the chat is open and scroll down.
    ref.listen(provider, (prev, next) {
      final before = prev?.messages.value?.length ?? 0;
      final after = next.messages.value?.length ?? 0;
      if (after != before || prev?.conversation == null) {
        _vm.markRead();
        _scrollToEnd();
      }
    });
    final c = state.conversation;
    final title = c?.titleFor(state.me) ?? 'Chat';
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title.isEmpty ? 'Chat' : title),
            if (c != null) Text(c.jobTitle, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: AsyncValueView<List<ChatMessage>>(
                value: state.messages,
                data: (msgs) => msgs.isEmpty
                    ? const EmptyView(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: 'Say hello',
                        message: 'Messages are delivered instantly to the other person.',
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        itemCount: msgs.length,
                        itemBuilder: (_, i) {
                          final m = msgs[i];
                          final mine = m.senderId == state.me;
                          return MessageBubble(
                            key: ValueKey(m.id),
                            message: m,
                            mine: mine,
                            read: state.isRead(m),
                            onLongPress: m.deleted
                                ? null
                                : () => showMessageActions(
                                    context,
                                    message: m,
                                    mine: mine,
                                    onDelete: () => _vm.delete(m),
                                  ),
                          );
                        },
                      ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('chat_input'),
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(hintText: 'Write a message'),
                    ),
                  ),
                  IconButton.filled(
                    key: const Key('chat_send'),
                    tooltip: 'Send',
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded),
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
