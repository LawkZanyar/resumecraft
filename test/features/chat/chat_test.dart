import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/chat/data/chat_providers.dart';
import 'package:resumecraft/features/chat/data/fake_chat_repository.dart';
import 'package:resumecraft/features/chat/data/firestore_chat_repository.dart';
import 'package:resumecraft/features/chat/presentation/viewmodels/chat_view_models.dart';
import 'package:resumecraft/features/chat/presentation/views/chat_screen.dart';
import 'package:resumecraft/features/chat/presentation/views/conversation_list_screen.dart';
import 'package:resumecraft/shared/data/fakes/fake_auth_repository.dart';
import 'package:resumecraft/shared/data/sample/sample_employer.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

Conversation draft({String job = 'job-1', String seeker = 'sara', String employer = 'omar'}) =>
    Conversation(
      id: Conversation.idFor(jobId: job, seekerId: seeker),
      seekerId: seeker,
      employerId: employer,
      jobId: job,
      seekerName: 'Sara',
      companyName: 'Nova',
      jobTitle: 'Dev',
      createdAt: DateTime(2026, 11, 20),
    );

void main() {
  group('FakeChatRepository', () {
    test('opening twice returns the same conversation', () async {
      final repo = FakeChatRepository(seedSamples: false);
      final a = (await repo.openConversation(draft())).unwrap();
      final b = (await repo.openConversation(draft())).unwrap();
      expect(a.id, 'job-1_sara');
      expect(b.id, a.id);
    });

    test('sending updates the last message and the other unread count', () async {
      final repo = FakeChatRepository(seedSamples: false);
      await repo.openConversation(draft());
      await repo.sendMessage(conversationId: 'job-1_sara', senderId: 'sara', text: ' Hello ');
      final c = (await repo.watchConversation('job-1_sara').first)!;
      expect(c.lastMessage!.text, 'Hello');
      expect(c.unreadFor('omar'), 1);
      expect(c.unreadFor('sara'), 0);
      final msgs = await repo.watchMessages('job-1_sara').first;
      expect(msgs.single.senderId, 'sara');
    });

    test('reading clears the count and marks my message as read', () async {
      final repo = FakeChatRepository(seedSamples: false, clock: () => DateTime(2026, 11, 21, 10));
      await repo.openConversation(draft());
      final m = (await repo.sendMessage(
        conversationId: 'job-1_sara',
        senderId: 'sara',
        text: 'Hi',
      )).unwrap();
      var c = (await repo.watchConversation('job-1_sara').first)!;
      expect(c.isReadBy('omar', m), isFalse);
      await repo.markRead(conversationId: 'job-1_sara', userId: 'omar');
      c = (await repo.watchConversation('job-1_sara').first)!;
      expect(c.unreadFor('omar'), 0);
      expect(c.isReadBy('omar', m), isTrue);
    });

    test('only the sender can delete a message, and it shows as deleted', () async {
      final repo = FakeChatRepository(seedSamples: false);
      await repo.openConversation(draft());
      final m = (await repo.sendMessage(
        conversationId: 'job-1_sara',
        senderId: 'sara',
        text: 'Oops',
      )).unwrap();
      final denied = await repo.deleteMessage(
        conversationId: 'job-1_sara',
        messageId: m.id,
        userId: 'omar',
      );
      expect(denied.failureOrNull?.kind, FailureKind.permission);
      await repo.deleteMessage(conversationId: 'job-1_sara', messageId: m.id, userId: 'sara');
      final msgs = await repo.watchMessages('job-1_sara').first;
      expect(msgs.single.deleted, isTrue);
      expect(msgs.single.text, isEmpty);
    });

    test('outsiders cannot send', () async {
      final repo = FakeChatRepository(seedSamples: false);
      await repo.openConversation(draft());
      final r = await repo.sendMessage(conversationId: 'job-1_sara', senderId: 'zed', text: 'x');
      expect(r.isOk, isFalse);
    });
  });

  group('FirestoreChatRepository', () {
    test('creates, sends, counts unread and lists by participant', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreChatRepository(db);
      await repo.openConversation(draft());
      await repo.sendMessage(conversationId: 'job-1_sara', senderId: 'omar', text: 'Welcome');
      await Future<void>.delayed(Duration.zero);
      final list = await repo.watchConversations('sara').first;
      expect(list.single.lastMessage!.text, 'Welcome');
      expect(list.single.unreadFor('sara'), 1);
      expect(await repo.watchConversations('zed').first, isEmpty);
      final msgs = await repo.watchMessages('job-1_sara').first;
      expect(msgs.single.text, 'Welcome');
      await repo.markRead(conversationId: 'job-1_sara', userId: 'sara');
      await Future<void>.delayed(Duration.zero);
      expect((await repo.watchConversation('job-1_sara').first)!.unreadFor('sara'), 0);
    });
  });

  group('screens', () {
    Future<ProviderContainer> asSeeker(WidgetTester tester, Widget screen) async {
      final c = await pumpScreen(
        tester,
        screen,
        overrides: [chatRepositoryProvider.overrideWithValue(FakeChatRepository())],
      );
      await signInSample(c);
      await tester.pumpAndSettle();
      return c;
    }

    testWidgets('the conversation list shows the sample chat with an unread badge', (tester) async {
      await asSeeker(tester, const ConversationListScreen());
      expect(find.text(sampleCompanyName), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('sending a message shows it and clears my unread count', (tester) async {
      final id = Conversation.idFor(jobId: sampleEmployerPosts[1].jobId, seekerId: sampleSeekerId);
      final c = await asSeeker(tester, ChatScreen(conversationId: id));
      expect(find.textContaining('Thursday works'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('chat_input')), 'See you then!');
      await tester.tap(find.byKey(const Key('chat_send')));
      await tester.pumpAndSettle();
      expect(find.text('See you then!'), findsOneWidget);
      expect(c.read(unreadMessagesProvider), 0);
    });

    testWidgets('the employer sees the same chat from the other side', (tester) async {
      final repo = FakeChatRepository();
      final c = await pumpScreen(
        tester,
        const ConversationListScreen(),
        overrides: [chatRepositoryProvider.overrideWithValue(repo)],
      );
      await c
          .read(authRepositoryProvider)
          .signIn(
            email: FakeAuthRepository.sampleEmployerEmail,
            password: FakeAuthRepository.samplePassword,
          );
      await tester.pumpAndSettle();
      expect(find.text('Sara Ahmed'), findsOneWidget);
    });
  });
}
