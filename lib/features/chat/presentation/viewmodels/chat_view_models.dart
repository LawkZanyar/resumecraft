import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../auth/data/account_providers.dart';
import '../../../push/data/push_providers.dart';
import '../../data/chat_providers.dart';

/// The signed-in user's conversations, newest activity first.
final conversationsProvider = StreamProvider.autoDispose<List<Conversation>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(chatRepositoryProvider).watchConversations(uid);
});

/// Total unread messages, for the badges on Messages.
final unreadMessagesProvider = Provider.autoDispose<int>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return 0;
  final list = ref.watch(conversationsProvider).value ?? const <Conversation>[];
  return list.fold(0, (sum, c) => sum + c.unreadFor(uid));
});

/// ViewModel of the conversation list (Messages).
class ConversationListViewModel extends Notifier<AsyncValue<List<Conversation>>> {
  @override
  AsyncValue<List<Conversation>> build() => ref.watch(conversationsProvider);

  String? get me => ref.read(currentUserIdProvider);

  void refresh() => ref.invalidate(conversationsProvider);
}

final conversationListViewModelProvider =
    NotifierProvider.autoDispose<ConversationListViewModel, AsyncValue<List<Conversation>>>(
      ConversationListViewModel.new,
    );

/// What one chat screen shows.
class ChatState {
  const ChatState({this.conversation, this.messages = const AsyncLoading(), this.me = ''});

  final Conversation? conversation;
  final AsyncValue<List<ChatMessage>> messages;
  final String me;

  /// True when [m] is mine and the other person has opened the chat since.
  bool isRead(ChatMessage m) {
    final c = conversation;
    return c != null && m.senderId == me && c.isReadBy(c.otherId(me), m);
  }
}

// Both streams depend on the signed-in user, so switching accounts opens new
// listeners instead of reusing the previous user's (closed) ones.
final _conversationProvider = StreamProvider.autoDispose.family<Conversation?, String>((ref, id) {
  if (ref.watch(currentUserIdProvider) == null) return Stream.value(null);
  return ref.watch(chatRepositoryProvider).watchConversation(id);
});

final _messagesProvider = StreamProvider.autoDispose.family<List<ChatMessage>, String>((ref, id) {
  if (ref.watch(currentUserIdProvider) == null) return Stream.value(const []);
  return ref.watch(chatRepositoryProvider).watchMessages(id);
});

/// ViewModel of one chat: messages, sending, read status and deleting own
/// messages.
class ChatViewModel extends Notifier<ChatState> {
  ChatViewModel(this.conversationId);

  final String conversationId;

  @override
  ChatState build() => ChatState(
    conversation: ref.watch(_conversationProvider(conversationId)).value,
    messages: ref.watch(_messagesProvider(conversationId)),
    me: ref.watch(currentUserIdProvider) ?? '',
  );

  ChatRepository get _repo => ref.read(chatRepositoryProvider);

  /// Sends [text]; returns an error message to show, or null.
  Future<String?> send(String text) async {
    final t = text.trim();
    if (t.isEmpty || state.me.isEmpty) return null;
    if (t.length > 2000) return 'Messages can be at most 2000 characters.';
    final r = await _repo.sendMessage(conversationId: conversationId, senderId: state.me, text: t);
    // Notify the other person's phones (push Worker); never blocks the chat.
    if (r.isOk) ref.read(pushTriggerProvider).chatMessage(conversationId).ignore();
    return r.failureOrNull?.message;
  }

  /// Called when the chat is open: clears my unread count and marks the
  /// other person's messages as read.
  Future<void> markRead() async {
    final c = state.conversation;
    if (c == null || state.me.isEmpty) return;
    final unread = c.unreadFor(state.me) > 0;
    final last = c.lastMessage;
    final seen = c.lastRead[state.me];
    final behind = last != null && (seen == null || seen.isBefore(last.sentAt));
    if (unread || behind) {
      await _repo.markRead(conversationId: conversationId, userId: state.me);
    }
  }

  Future<String?> delete(ChatMessage m) async {
    final r = await _repo.deleteMessage(
      conversationId: conversationId,
      messageId: m.id,
      userId: state.me,
    );
    return r.failureOrNull?.message;
  }
}

final chatViewModelProvider = NotifierProvider.autoDispose.family<ChatViewModel, ChatState, String>(
  ChatViewModel.new,
);

/// Starts (or reopens) the chat about one job between a job seeker and the
/// employer who posted it. Used from applications and job pages.
class StartChatViewModel extends Notifier<void> {
  @override
  void build() {}

  /// Returns the conversation id, or a failure.
  Future<Result<String>> start({
    required Job job,
    required String seekerId,
    required String seekerName,
    String? applicationId,
  }) async {
    final employerId = job.employerId;
    if (employerId == null) {
      return const Result.err(Failure.validation('Chat is only for jobs posted in the app.'));
    }
    final draft = Conversation(
      id: Conversation.idFor(jobId: job.jobId, seekerId: seekerId),
      seekerId: seekerId,
      employerId: employerId,
      jobId: job.jobId,
      seekerName: seekerName,
      companyName: job.company,
      jobTitle: job.title,
      applicationId: applicationId,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    final r = await ref.read(chatRepositoryProvider).openConversation(draft);
    return r.map((c) => c.id);
  }
}

final startChatViewModelProvider = NotifierProvider.autoDispose<StartChatViewModel, void>(
  StartChatViewModel.new,
);
