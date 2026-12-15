import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../../core/widgets/state_views.dart';
import '../viewmodels/chat_view_models.dart';
import '../widgets/chat_widgets.dart';
import 'chat_screen.dart';

/// Messages: every conversation of the signed-in user, live. The employer
/// opens it as a tab; the job seeker from Home and from applications.
/// On wide screens (landscape) the open chat is shown next to the list.
class ConversationListScreen extends ConsumerStatefulWidget {
  const ConversationListScreen({super.key});

  @override
  ConsumerState<ConversationListScreen> createState() => _ConversationListScreenState();
}

class _ConversationListScreenState extends ConsumerState<ConversationListScreen> {
  String? _open;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(conversationListViewModelProvider);
    final vm = ref.read(conversationListViewModelProvider.notifier);
    final me = vm.me ?? '';
    final twoPanes = useTwoPanes(context);
    final list = AsyncValueView(
      value: state,
      onRetry: vm.refresh,
      data: (list) => list.isEmpty
          ? const EmptyView(
              icon: Icons.forum_outlined,
              title: 'No conversations yet',
              message:
                  'Start a chat from an application or a job posted in the app. '
                  'New messages appear here at once.',
            )
          : RefreshIndicator(
              onRefresh: () async => vm.refresh(),
              child: ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) => ConversationTile(
                  key: ValueKey(list[i].id),
                  conversation: list[i],
                  me: me,
                  selected: twoPanes && list[i].id == _open,
                  onTap: () => twoPanes
                      ? setState(() => _open = list[i].id)
                      : context.push(Routes.chat(list[i].id)),
                ),
              ),
            ),
    );
    final open = _open ?? state.value?.firstOrNull?.id;
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: TwoPane(
        listWidth: 300,
        list: list,
        details: open == null
            ? const EmptyView(icon: Icons.chat_outlined, title: 'Choose a conversation')
            : ChatScreen(key: ValueKey(open), conversationId: open, embedded: true),
      ),
    );
  }
}
