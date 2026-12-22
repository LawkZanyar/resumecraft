import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../../../shared/domain/domain.dart';
import '../../auth/data/account_providers.dart';
import 'push_messaging.dart';

/// FCM in live mode; nothing in sample mode and tests.
final pushMessagingProvider = Provider<PushMessaging>(
  (ref) => AppConfig.useFakes ? NoPushMessaging() : FirebasePushMessaging(),
);

/// Saves and removes this device's token in `users/{uid}.fcmTokens`.
abstract interface class PushTokenStore {
  Future<void> add(String uid, String token);
  Future<void> remove(String uid, String token);
}

class FirestorePushTokenStore implements PushTokenStore {
  FirestorePushTokenStore(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _user(String uid) => _db.collection('users').doc(uid);

  @override
  Future<void> add(String uid, String token) => _user(uid).update({
    'fcmTokens': FieldValue.arrayUnion([token]),
  });

  @override
  Future<void> remove(String uid, String token) => _user(uid).update({
    'fcmTokens': FieldValue.arrayRemove([token]),
  });
}

class NoPushTokenStore implements PushTokenStore {
  @override
  Future<void> add(String uid, String token) async {}

  @override
  Future<void> remove(String uid, String token) async {}
}

final pushTokenStoreProvider = Provider<PushTokenStore>(
  (ref) =>
      AppConfig.useFakes ? NoPushTokenStore() : FirestorePushTokenStore(FirebaseFirestore.instance),
);

/// Asks the push Worker to notify the other person. Does nothing when
/// `PUSH_WORKER_URL` is empty; failures never affect the chat or the status
/// change itself.
class PushTrigger {
  PushTrigger({required this.url, required this.idToken, http.Client? client})
    : _client = client ?? http.Client();

  final String url;
  final Future<String?> Function() idToken;
  final http.Client _client;

  bool get enabled => url.isNotEmpty;

  /// A new chat message in [conversationId].
  Future<bool> chatMessage(String conversationId) =>
      _send({'type': 'chat', 'conversationId': conversationId});

  /// The employer changed the status of [applicationId].
  Future<bool> statusChanged(String applicationId) =>
      _send({'type': 'status', 'applicationId': applicationId});

  Future<bool> _send(Map<String, String> body) async {
    if (!enabled) return false;
    try {
      final token = await idToken();
      if (token == null) return false;
      final r = await _client
          .post(
            Uri.parse('${url.replaceAll(RegExp(r'/+$'), '')}/notify'),
            headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Push trigger failed: $e');
      return false;
    }
  }
}

final pushTriggerProvider = Provider<PushTrigger>(
  (ref) => PushTrigger(
    url: AppConfig.pushWorkerUrl,
    idToken: () => ref.read(authRepositoryProvider).idToken(),
  ),
);

/// Where a tapped notification leads, by role.
String? pushRoute(PushMessage m, UserRole role) => switch (m.type) {
  'chat' when m.conversationId != null => '/chat/${m.conversationId}',
  'status' when m.applicationId != null =>
    role == UserRole.employer
        ? '/applicants/${m.applicationId}'
        : '/jobs/tracker/${m.applicationId}',
  _ => null,
};
