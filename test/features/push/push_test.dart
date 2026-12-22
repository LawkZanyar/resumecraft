import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:resumecraft/app/theme/app_theme.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/push/data/push_messaging.dart';
import 'package:resumecraft/features/push/data/push_providers.dart';
import 'package:resumecraft/features/push/presentation/viewmodels/push_view_model.dart';
import 'package:resumecraft/features/push/presentation/widgets/push_banner_host.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

/// FCM driven by the test.
class FakePush implements PushMessaging {
  FakePush({this.allowed = true, this.deviceToken = 'device-1'});

  final bool allowed;
  final String? deviceToken;
  final foreground = StreamController<PushMessage>.broadcast();
  final opened = StreamController<PushMessage>.broadcast();
  final refresh = StreamController<String>.broadcast();

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<String?> token() async => deviceToken;

  @override
  Stream<String> get onTokenRefresh => refresh.stream;

  @override
  Stream<PushMessage> get onForeground => foreground.stream;

  @override
  Stream<PushMessage> get onOpened => opened.stream;

  @override
  Future<PushMessage?> initialMessage() async => null;

  @override
  Future<void> deleteToken() async {}
}

/// Remembers token changes instead of writing to Firestore.
class RecordingTokens implements PushTokenStore {
  final saved = <String, Set<String>>{};

  @override
  Future<void> add(String uid, String token) async => (saved[uid] ??= {}).add(token);

  @override
  Future<void> remove(String uid, String token) async => saved[uid]?.remove(token);
}

const chatMessage = PushMessage(
  title: 'Omar Haddad',
  body: 'Can you come on Monday?',
  data: {'type': 'chat', 'conversationId': 'nova-02_sample-user'},
);

void main() {
  group('PushTrigger', () {
    test('does nothing when no Worker URL is set', () async {
      var calls = 0;
      final t = PushTrigger(
        url: '',
        idToken: () async => 'tok',
        client: MockClient((_) async {
          calls++;
          return http.Response('', 200);
        }),
      );
      expect(await t.chatMessage('c1'), isFalse);
      expect(calls, 0);
    });

    test('sends the ID token and what happened to the Worker', () async {
      late http.Request sent;
      final t = PushTrigger(
        url: 'https://push.example.workers.dev/',
        idToken: () async => 'id-token-123',
        client: MockClient((r) async {
          sent = r;
          return http.Response('{"sent":1}', 200);
        }),
      );
      expect(await t.statusChanged('app-1'), isTrue);
      expect(sent.url.toString(), 'https://push.example.workers.dev/notify');
      expect(sent.headers['Authorization'], 'Bearer id-token-123');
      expect(jsonDecode(sent.body), {'type': 'status', 'applicationId': 'app-1'});
    });

    test('a failing Worker never throws', () async {
      final t = PushTrigger(
        url: 'https://push.example.workers.dev',
        idToken: () async => 'tok',
        client: MockClient((_) async => throw Exception('down')),
      );
      expect(await t.chatMessage('c1'), isFalse);
    });
  });

  test('a tapped notification opens the chat or the application, by role', () {
    expect(pushRoute(chatMessage, UserRole.seeker), '/chat/nova-02_sample-user');
    const status = PushMessage(
      title: 'Nova Tech HR',
      body: 'Your application is now: Interview',
      data: {'type': 'status', 'applicationId': 'a1'},
    );
    expect(pushRoute(status, UserRole.seeker), '/jobs/tracker/a1');
    expect(pushRoute(status, UserRole.employer), '/applicants/a1');
    expect(pushRoute(const PushMessage(title: 't', body: 'b'), UserRole.seeker), isNull);
  });

  group('PushViewModel', () {
    Future<(ProviderContainer, FakePush, RecordingTokens)> setUp({bool allowed = true}) async {
      final push = FakePush(allowed: allowed);
      final tokens = RecordingTokens();
      final c = ProviderContainer(
        overrides: [
          ...await baseOverrides(),
          pushMessagingProvider.overrideWithValue(push),
          pushTokenStoreProvider.overrideWithValue(tokens),
        ],
      );
      addTearDown(c.dispose);
      c.listen(pushViewModelProvider, (_, _) {});
      await signInSample(c);
      for (var i = 0; i < 50 && !c.read(pushViewModelProvider).registered; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      return (c, push, tokens);
    }

    test('after sign-in the device token is saved on the profile', () async {
      final (c, _, tokens) = await setUp();
      final uid = c.read(currentUserIdProvider)!;
      expect(tokens.saved[uid], {'device-1'});
      expect(c.read(pushViewModelProvider).permitted, isTrue);
    });

    test('a refreshed token is saved too, and signing out forgets the device', () async {
      final (c, push, tokens) = await setUp();
      final uid = c.read(currentUserIdProvider)!;
      push.refresh.add('device-2');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(tokens.saved[uid], containsAll(['device-1', 'device-2']));
      await c.read(pushViewModelProvider.notifier).forgetDevice();
      expect(tokens.saved[uid], isNot(contains('device-2')));
    });

    test('a message while the app is open becomes a banner', () async {
      final (c, push, _) = await setUp();
      push.foreground.add(chatMessage);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(c.read(pushViewModelProvider).banner?.body, 'Can you come on Monday?');
      c.read(pushViewModelProvider.notifier).dismissBanner();
      expect(c.read(pushViewModelProvider).banner, isNull);
    });

    test('without permission the app still works (no banner, flag false)', () async {
      final (c, _, _) = await setUp(allowed: false);
      expect(c.read(pushViewModelProvider).permitted, isFalse);
    });
  });

  testWidgets('the banner shows the message above the screen and can be dismissed', (tester) async {
    final push = FakePush();
    final c = ProviderContainer(
      overrides: [
        ...await baseOverrides(),
        pushMessagingProvider.overrideWithValue(push),
        pushTokenStoreProvider.overrideWithValue(RecordingTokens()),
      ],
    );
    addTearDown(c.dispose);
    await signInSample(c);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (_, child) => PushBannerHost(child: child!),
          home: const Scaffold(body: Text('Home')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    push.foreground.add(chatMessage);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('push_banner')), findsOneWidget);
    expect(find.text('Can you come on Monday?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('push_banner_dismiss')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('push_banner')), findsNothing);
  });
}
