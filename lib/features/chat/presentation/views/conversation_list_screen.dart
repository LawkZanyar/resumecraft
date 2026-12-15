import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/widgets/state_views.dart';
import '../viewmodels/chat_view_models.dart';
import '../widgets/chat_widgets.dart';

/// Messages: every conversation of the signed-in user, live. The employer
/// opens it as a tab; the job seeker from Home and from applications.
class ConversationListScreen extends ConsumerWidget {
  const ConversationListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(conversationListViewModelProvider);
    final vm = ref.read(conversationListViewModelProvider.notifier);
    final me = vm.me ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: AsyncValueView(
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
                    onTap: () => context.push(Routes.chat(list[i].id)),
                  ),
                ),
              ),
      ),
    );
  }
}
