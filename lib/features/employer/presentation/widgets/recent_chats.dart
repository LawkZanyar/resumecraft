import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../auth/data/account_providers.dart';
import '../../../chat/presentation/viewmodels/chat_view_models.dart';
import '../../../chat/presentation/widgets/chat_widgets.dart';

/// The three most recent conversations, for the employer dashboard.
class RecentChats extends ConsumerWidget {
  const RecentChats({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(conversationsProvider).value ?? const [];
    final me = ref.watch(currentUserIdProvider) ?? '';
    if (list.isEmpty) {
      return const AppCard(child: Text('No messages yet. Start a chat from an applicant.'));
    }
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final c in list.take(3))
            ConversationTile(conversation: c, me: me, onTap: () => context.push(Routes.chat(c.id))),
        ],
      ),
    );
  }
}
