import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/interview/data/interview_providers.dart';
import 'package:resumecraft/features/interview/presentation/views/interview_history_screen.dart';
import 'package:resumecraft/shared/data/fakes/fake_interview_repository.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

InterviewSession session(String id, int score, DateTime at, {String uid = 'sample-user'}) =>
    InterviewSession(
      sessionId: id,
      userId: uid,
      jobTitle: 'Flutter developer',
      category: 'Technical',
      createdAt: at,
      overallScore: score,
      evaluation: const InterviewReport(summary: 'Good'),
    );

void main() {
  test('the trend compares the newest half with the older half', () {
    final d = DateTime(2026, 12);
    expect(interviewTrend([session('c', 80, d), session('b', 70, d), session('a', 60, d)]), 15);
    expect(interviewTrend([session('a', 60, d)]), 0);
  });

  testWidgets('history lists finished interviews with scores and the trend', (tester) async {
    final repo = FakeInterviewRepository();
    final c = await pumpScreen(
      tester,
      const InterviewHistoryScreen(),
      overrides: [interviewRepositoryProvider.overrideWithValue(repo)],
    );
    await signInSample(c);
    final uid = c.read(authRepositoryProvider).currentUser!.uid;
    await tester.runAsync(() async {
      await repo.saveSession(session('s1', 55, DateTime(2026, 12, 1), uid: uid));
      await repo.saveSession(session('s2', 75, DateTime(2026, 12, 8), uid: uid));
    });
    await tester.pumpAndSettle();
    expect(find.text('75/100'), findsOneWidget);
    expect(find.text('55/100'), findsOneWidget);
    expect(find.textContaining('20 points higher'), findsOneWidget);
  });

  testWidgets('without finished interviews it invites you to practise', (tester) async {
    final c = await pumpScreen(
      tester,
      const InterviewHistoryScreen(),
      overrides: [interviewRepositoryProvider.overrideWithValue(FakeInterviewRepository())],
    );
    await signInSample(c);
    await tester.pumpAndSettle();
    expect(find.text('No finished interviews yet'), findsOneWidget);
  });
}
