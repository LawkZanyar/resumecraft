import 'map_utils.dart';

/// `conversations/{id}`: one chat per (job seeker, employer, job).
///
/// The id is `<jobId>_<seekerId>`, so starting a chat twice opens the same one.
class Conversation {
  const Conversation({
    required this.id,
    required this.seekerId,
    required this.employerId,
    required this.jobId,
    required this.createdAt,
    this.seekerName = '',
    this.employerName = '',
    this.companyName = '',
    this.jobTitle = '',
    this.applicationId,
    this.lastMessage,
    this.unread = const {},
    this.lastRead = const {},
    this.updatedAt,
  });

  static String idFor({required String jobId, required String seekerId}) => '${jobId}_$seekerId';

  final String id;
  final String seekerId;
  final String employerId;
  final String jobId;
  final String seekerName;
  final String employerName;
  final String companyName;
  final String jobTitle;
  final String? applicationId;
  final ChatMessage? lastMessage;

  /// Unread message count per user id.
  final Map<String, int> unread;

  /// When each user last opened the chat; drives the "Read" ticks.
  final Map<String, DateTime> lastRead;
  final DateTime createdAt;
  final DateTime? updatedAt;

  List<String> get participants => [seekerId, employerId];

  String otherId(String me) => me == seekerId ? employerId : seekerId;

  /// The name to show to [me]: the employer's company for seekers, the
  /// seeker's name for employers.
  String titleFor(String me) {
    if (me == seekerId) return companyName.isNotEmpty ? companyName : employerName;
    return seekerName;
  }

  int unreadFor(String uid) => unread[uid] ?? 0;

  /// True when [other] has opened the chat after [m] was sent.
  bool isReadBy(String other, ChatMessage m) {
    final seen = lastRead[other];
    return seen != null && !seen.isBefore(m.sentAt);
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'participants': participants,
    'seekerId': seekerId,
    'employerId': employerId,
    'jobId': jobId,
    'seekerName': seekerName,
    'employerName': employerName,
    'companyName': companyName,
    'jobTitle': jobTitle,
    'applicationId': applicationId,
    'lastMessage': lastMessage?.toMap(),
    'unread': unread,
    'lastRead': {for (final e in lastRead.entries) e.key: dateToStr(e.value)},
    'createdAt': dateToStr(createdAt),
    'updatedAt': dateToStr(updatedAt),
  };

  factory Conversation.fromMap(Map<String, Object?> m) => Conversation(
    id: str(m['id']),
    seekerId: str(m['seekerId']),
    employerId: str(m['employerId']),
    jobId: str(m['jobId']),
    seekerName: str(m['seekerName']),
    employerName: str(m['employerName']),
    companyName: str(m['companyName']),
    jobTitle: str(m['jobTitle']),
    applicationId: strOrNull(m['applicationId']),
    lastMessage: m['lastMessage'] is Map ? ChatMessage.fromMap(asMap(m['lastMessage'])) : null,
    unread: {for (final e in asMap(m['unread']).entries) e.key: intOf(e.value)},
    lastRead: {
      for (final e in asMap(m['lastRead']).entries)
        if (dateOrNull(e.value) != null) e.key: dateOrNull(e.value)!,
    },
    createdAt: dateOf(m['createdAt']),
    updatedAt: dateOrNull(m['updatedAt']),
  );

  Conversation copyWith({
    ChatMessage? lastMessage,
    Map<String, int>? unread,
    Map<String, DateTime>? lastRead,
    DateTime? updatedAt,
  }) => Conversation(
    id: id,
    seekerId: seekerId,
    employerId: employerId,
    jobId: jobId,
    seekerName: seekerName,
    employerName: employerName,
    companyName: companyName,
    jobTitle: jobTitle,
    applicationId: applicationId,
    lastMessage: lastMessage ?? this.lastMessage,
    unread: unread ?? this.unread,
    lastRead: lastRead ?? this.lastRead,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// `conversations/{id}/messages/{messageId}`.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.sentAt,
    this.deleted = false,
    this.isPending = false,
  });

  final String id;
  final String senderId;
  final String text;
  final DateTime sentAt;

  /// Deleted by the sender: shown as "Message deleted".
  final bool deleted;

  /// Written on this device but not yet confirmed by the server (offline).
  final bool isPending;

  ChatMessage copyWith({bool? deleted, String? text, bool? isPending}) => ChatMessage(
    id: id,
    senderId: senderId,
    text: text ?? this.text,
    sentAt: sentAt,
    deleted: deleted ?? this.deleted,
    isPending: isPending ?? this.isPending,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'senderId': senderId,
    'text': text,
    'sentAt': dateToStr(sentAt),
    'deleted': deleted,
  };

  factory ChatMessage.fromMap(Map<String, Object?> m, {bool isPending = false}) => ChatMessage(
    id: str(m['id']),
    senderId: str(m['senderId']),
    text: str(m['text']),
    sentAt: dateOf(m['sentAt']),
    deleted: boolOf(m['deleted']),
    isPending: isPending,
  );
}
