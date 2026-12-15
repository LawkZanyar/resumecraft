import 'dart:async';

import '../../../shared/data/fakes/fake_stream.dart';
import '../../../shared/data/sample/sample_employer.dart';
import '../../../shared/domain/domain.dart';

/// In-memory chat for sample mode and tests, seeded with one labeled sample
/// conversation between the sample job seeker and the sample employer.
class FakeChatRepository implements ChatRepository {
  FakeChatRepository({bool seedSamples = true, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    if (seedSamples) _seed();
  }

  final DateTime Function() _clock;
  final Map<String, Conversation> _conversations = {};
  final Map<String, List<ChatMessage>> _messages = {};
  final StreamController<void> _changes = StreamController.broadcast();
  int _nextId = 1;

  void _seed() {
    final job = sampleEmployerPosts[1];
    final id = Conversation.idFor(jobId: job.jobId, seekerId: sampleSeekerId);
    final now = _clock();
    final msgs = [
      ChatMessage(
        id: 'sample-m1',
        senderId: sampleEmployerId,
        text:
            'Hello Sara, thanks for applying. Are you free for a short call on Thursday? (Sample)',
        sentAt: now.subtract(const Duration(days: 3, hours: 2)),
      ),
      ChatMessage(
        id: 'sample-m2',
        senderId: sampleSeekerId,
        text: 'Hello! Yes, Thursday works for me. (Sample)',
        sentAt: now.subtract(const Duration(days: 3, hours: 1)),
      ),
      ChatMessage(
        id: 'sample-m3',
        senderId: sampleEmployerId,
        text: 'Great, we will send the details. (Sample)',
        sentAt: now.subtract(const Duration(days: 2)),
      ),
    ];
    _messages[id] = msgs;
    _conversations[id] = Conversation(
      id: id,
      seekerId: sampleSeekerId,
      employerId: sampleEmployerId,
      jobId: job.jobId,
      seekerName: 'Sara Ahmed',
      employerName: sampleEmployerName,
      companyName: sampleCompanyName,
      jobTitle: job.title,
      applicationId: 'sample-inapp-sara-1',
      lastMessage: msgs.last,
      unread: {sampleSeekerId: 1},
      lastRead: {sampleEmployerId: now.subtract(const Duration(days: 2))},
      createdAt: now.subtract(const Duration(days: 3, hours: 2)),
      updatedAt: msgs.last.sentAt,
    );
  }

  List<Conversation> _forUser(String uid) =>
      _conversations.values.where((c) => c.participants.contains(uid)).toList()
        ..sort((a, b) => (b.updatedAt ?? b.createdAt).compareTo(a.updatedAt ?? a.createdAt));

  @override
  Stream<List<Conversation>> watchConversations(String userId) =>
      watchWithInitial(() => _forUser(userId), _changes.stream);

  @override
  Stream<Conversation?> watchConversation(String conversationId) =>
      watchWithInitial(() => _conversations[conversationId], _changes.stream);

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) =>
      watchWithInitial(() => List.of(_messages[conversationId] ?? const []), _changes.stream);

  @override
  Future<Result<Conversation>> openConversation(Conversation draft) async {
    final existing = _conversations[draft.id];
    if (existing != null) return Result.ok(existing);
    _conversations[draft.id] = draft;
    _messages[draft.id] = [];
    _changes.add(null);
    return Result.ok(draft);
  }

  @override
  Future<Result<ChatMessage>> sendMessage({
    required String conversationId,
    required String senderId,
    required String text,
  }) async {
    final c = _conversations[conversationId];
    if (c == null) return const Result.err(Failure.notFound());
    if (!c.participants.contains(senderId)) {
      return const Result.err(Failure.permission('You are not part of this chat.'));
    }
    final m = ChatMessage(
      id: 'm-${_nextId++}',
      senderId: senderId,
      text: text.trim(),
      sentAt: _clock(),
    );
    _messages[conversationId] = [...?_messages[conversationId], m];
    final other = c.otherId(senderId);
    _conversations[conversationId] = c.copyWith(
      lastMessage: m,
      updatedAt: m.sentAt,
      unread: {...c.unread, other: c.unreadFor(other) + 1},
      lastRead: {...c.lastRead, senderId: m.sentAt},
    );
    _changes.add(null);
    return Result.ok(m);
  }

  @override
  Future<Result<void>> markRead({required String conversationId, required String userId}) async {
    final c = _conversations[conversationId];
    if (c == null) return const Result.err(Failure.notFound());
    _conversations[conversationId] = c.copyWith(
      unread: {...c.unread, userId: 0},
      lastRead: {...c.lastRead, userId: _clock()},
    );
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteMessage({
    required String conversationId,
    required String messageId,
    required String userId,
  }) async {
    final list = _messages[conversationId];
    final i = list?.indexWhere((m) => m.id == messageId) ?? -1;
    if (list == null || i < 0) return const Result.err(Failure.notFound());
    if (list[i].senderId != userId) {
      return const Result.err(Failure.permission('You can only delete your own messages.'));
    }
    list[i] = list[i].copyWith(deleted: true, text: '');
    final c = _conversations[conversationId]!;
    if (c.lastMessage?.id == messageId) {
      _conversations[conversationId] = c.copyWith(lastMessage: list[i]);
    }
    _changes.add(null);
    return const Result.ok(null);
  }
}
