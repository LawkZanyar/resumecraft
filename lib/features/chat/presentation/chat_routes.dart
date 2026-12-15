import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import 'views/chat_screen.dart';
import 'views/conversation_list_screen.dart';

/// Chat (Lawk): the job seeker's inbox and the chat screen, full screen for
/// both roles. The employer's Messages tab uses [ConversationListScreen].
final chatRoutes = <RouteBase>[
  GoRoute(path: Routes.inbox, builder: (_, _) => const ConversationListScreen()),
  GoRoute(
    path: '/chat/:id',
    builder: (_, s) => ChatScreen(conversationId: s.pathParameters['id']!),
  ),
];
