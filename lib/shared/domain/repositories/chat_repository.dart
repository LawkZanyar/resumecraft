import '../../../core/errors/result.dart';
import '../entities/conversation.dart';

/// Realtime chat between a job seeker and an employer (Sprint 2).
abstract interface class ChatRepository {
  /// The user's conversations, newest activity first.
  Stream<List<Conversation>> watchConversations(String userId);

  Stream<Conversation?> watchConversation(String conversationId);

  /// Messages of one conversation, oldest first.
  Stream<List<ChatMessage>> watchMessages(String conversationId);

  /// Opens the conversation for this job and seeker, creating it if needed.
  Future<Result<Conversation>> openConversation(Conversation draft);

  Future<Result<ChatMessage>> sendMessage({
    required String conversationId,
    required String senderId,
    required String text,
  });

  /// Resets the reader's unread count and records when they read the chat.
  Future<Result<void>> markRead({required String conversationId, required String userId});

  /// Deletes the sender's own message (it shows as "Message deleted").
  Future<Result<void>> deleteMessage({
    required String conversationId,
    required String messageId,
    required String userId,
  });
}
