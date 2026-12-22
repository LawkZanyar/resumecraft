import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// One push notification as the app sees it.
class PushMessage {
  const PushMessage({required this.title, required this.body, this.data = const {}});

  final String title;
  final String body;

  /// `type`: `chat` (with `conversationId`) or `status` (with `applicationId`).
  final Map<String, String> data;

  String get type => data['type'] ?? '';
  String? get conversationId => data['conversationId'];
  String? get applicationId => data['applicationId'];

  factory PushMessage.fromRemote(RemoteMessage m) => PushMessage(
    title: m.notification?.title ?? m.data['title']?.toString() ?? 'ResumeCraft AI',
    body: m.notification?.body ?? m.data['body']?.toString() ?? '',
    data: {for (final e in m.data.entries) e.key: '${e.value}'},
  );
}

/// Firebase Cloud Messaging behind an interface (tests and sample mode use
/// [NoPushMessaging]).
abstract interface class PushMessaging {
  /// Asks for permission to show notifications. True when allowed.
  Future<bool> requestPermission();

  /// This device's FCM token, or null when unavailable.
  Future<String?> token();

  Stream<String> get onTokenRefresh;

  /// Messages that arrive while the app is open (shown as an in-app banner).
  Stream<PushMessage> get onForeground;

  /// Notifications the user tapped while the app was in the background.
  Stream<PushMessage> get onOpened;

  /// The notification that started the app from the terminated state.
  Future<PushMessage?> initialMessage();

  Future<void> deleteToken();
}

/// Real FCM (`firebase_messaging`).
///
/// Uses the classic registration token, which the FCM HTTP v1 API accepts as
/// `message.token`. firebase_messaging 17 marks these calls deprecated in
/// favour of installation-ID "direct send"; the token API still works and is
/// what the Worker and the Firebase console's test message use.
// ignore_for_file: deprecated_member_use
class FirebasePushMessaging implements PushMessaging {
  FirebasePushMessaging([FirebaseMessaging? messaging])
    : _fm = messaging ?? FirebaseMessaging.instance;

  final FirebaseMessaging _fm;

  @override
  Future<bool> requestPermission() async {
    final s = await _fm.requestPermission();
    return s.authorizationStatus == AuthorizationStatus.authorized ||
        s.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<String?> token() async {
    try {
      return await _fm.getToken();
    } catch (e) {
      debugPrint('FCM token unavailable: $e');
      return null;
    }
  }

  @override
  Stream<String> get onTokenRefresh => _fm.onTokenRefresh;

  @override
  Stream<PushMessage> get onForeground => FirebaseMessaging.onMessage.map(PushMessage.fromRemote);

  @override
  Stream<PushMessage> get onOpened =>
      FirebaseMessaging.onMessageOpenedApp.map(PushMessage.fromRemote);

  @override
  Future<PushMessage?> initialMessage() async {
    final m = await _fm.getInitialMessage();
    return m == null ? null : PushMessage.fromRemote(m);
  }

  @override
  Future<void> deleteToken() => _fm.deleteToken();
}

/// No push at all: sample mode, tests and platforms without FCM.
class NoPushMessaging implements PushMessaging {
  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get onTokenRefresh => const Stream.empty();

  @override
  Stream<PushMessage> get onForeground => const Stream.empty();

  @override
  Stream<PushMessage> get onOpened => const Stream.empty();

  @override
  Future<PushMessage?> initialMessage() async => null;

  @override
  Future<void> deleteToken() async {}
}

/// Runs in a background isolate when a data message arrives while the app is
/// not open. Notification messages are shown by Android itself; nothing else
/// is needed here.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}
