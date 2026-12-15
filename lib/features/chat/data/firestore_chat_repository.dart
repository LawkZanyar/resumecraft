import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/domain/domain.dart';

/// Realtime chat in Cloud Firestore:
/// `conversations/{jobId_seekerId}` and `conversations/{id}/messages/{messageId}`.
///
/// Messages are written in a batch together with the conversation's last
/// message and the other person's unread count, so both change at once.
/// Firestore keeps writes made offline and sends them later; such messages
/// are reported with `isPending` ("Waiting to sync").
class FirestoreChatRepository implements ChatRepository {
  FirestoreChatRepository(this._db, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _clock;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('conversations');

  CollectionReference<Map<String, dynamic>> _msgs(String id) => _col.doc(id).collection('messages');

  static Failure _err(Object e) => e is Failure
      ? e
      : e is FirebaseException && e.code == 'permission-denied'
      ? const Failure.permission('You are not part of this chat.')
      : e is FirebaseException && e.code == 'unavailable'
      ? const Failure.offline()
      : Failure(FailureKind.storage, 'The message could not be saved.', cause: e);

  String _now() => _clock().toUtc().toIso8601String();

  @override
  Stream<List<Conversation>> watchConversations(String userId) =>
      _col.where('participants', arrayContains: userId).snapshots().map((s) {
        return s.docs.map((d) => Conversation.fromMap(d.data())).toList()
          ..sort((a, b) => (b.updatedAt ?? b.createdAt).compareTo(a.updatedAt ?? a.createdAt));
      });

  @override
  Stream<Conversation?> watchConversation(String conversationId) => _col
      .doc(conversationId)
      .snapshots()
      .map((s) => s.exists ? Conversation.fromMap(s.data()!) : null);

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) => _msgs(conversationId)
      .orderBy('sentAt')
      .snapshots(includeMetadataChanges: true)
      .map(
        (s) => [
          for (final d in s.docs)
            ChatMessage.fromMap(d.data(), isPending: d.metadata.hasPendingWrites),
        ],
      );

  @override
  Future<Result<Conversation>> openConversation(Conversation draft) => guard(() async {
    final ref = _col.doc(draft.id);
    final snap = await ref.get();
    if (snap.exists) return Conversation.fromMap(snap.data()!);
    await ref.set(draft.toMap());
    return draft;
  }, onError: _err);

  @override
  Future<Result<ChatMessage>> sendMessage({
    required String conversationId,
    required String senderId,
    required String text,
  }) => guard(() async {
    final conv = _col.doc(conversationId);
    final snap = await conv.get();
    if (!snap.exists) throw const Failure.notFound();
    final c = Conversation.fromMap(snap.data()!);
    final ref = _msgs(conversationId).doc();
    final m = ChatMessage(
      id: ref.id,
      senderId: senderId,
      text: text.trim(),
      sentAt: DateTime.parse(_now()),
    );
    final batch = _db.batch()
      ..set(ref, m.toMap())
      ..update(conv, {
        'lastMessage': m.toMap(),
        'updatedAt': _now(),
        'unread.${c.otherId(senderId)}': FieldValue.increment(1),
        'lastRead.$senderId': _now(),
      });
    // Offline: the batch is queued and committed when the phone is back
    // online; do not wait for the server here.
    batch.commit().ignore();
    return m;
  }, onError: _err);

  @override
  Future<Result<void>> markRead({required String conversationId, required String userId}) =>
      guard(() async {
        _col.doc(conversationId).update({'unread.$userId': 0, 'lastRead.$userId': _now()}).ignore();
      }, onError: _err);

  @override
  Future<Result<void>> deleteMessage({
    required String conversationId,
    required String messageId,
    required String userId,
  }) => guard(() async {
    final ref = _msgs(conversationId).doc(messageId);
    final snap = await ref.get();
    if (!snap.exists) throw const Failure.notFound();
    if (snap.data()!['senderId'] != userId) {
      throw const Failure.permission('You can only delete your own messages.');
    }
    await ref.update({'deleted': true, 'text': ''});
    final conv = await _col.doc(conversationId).get();
    final last = Conversation.fromMap(conv.data() ?? {}).lastMessage;
    if (last?.id == messageId) {
      await _col.doc(conversationId).update({
        'lastMessage': {...last!.toMap(), 'deleted': true, 'text': ''},
      });
    }
  }, onError: _err);
}
