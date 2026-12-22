import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/features/chat/data/chat_providers.dart';
import 'package:resumecraft/features/chat/data/fake_chat_repository.dart';
import 'package:resumecraft/features/chat/presentation/views/chat_screen.dart';
import 'package:resumecraft/shared/data/sample/sample_employer.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('long-press: copy any message, delete only my own', (tester) async {
    final repo = FakeChatRepository();
    final id = Conversation.idFor(jobId: sampleEmployerPosts[1].jobId, seekerId: sampleSeekerId);
    final c = await pumpScreen(
      tester,
      ChatScreen(conversationId: id),
      overrides: [chatRepositoryProvider.overrideWithValue(repo)],
    );
    await signInSample(c);
    await tester.pumpAndSettle();

    // The employer's message: copy only.
    await tester.longPress(find.textContaining('free for a short call'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('message_copy')), findsOneWidget);
    expect(find.byKey(const Key('message_delete')), findsNothing);
    await tester.tap(find.byKey(const Key('message_copy')));
    await tester.pumpAndSettle();
    expect(find.text('Message copied'), findsOneWidget);

    // My own message: delete after confirming.
    await tester.longPress(find.textContaining('Thursday works'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('message_delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Message deleted'), findsOneWidget);
    expect(find.textContaining('Thursday works'), findsNothing);
  });
}
