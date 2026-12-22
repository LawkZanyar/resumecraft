import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/features/interview/domain/adaptive_interview.dart';
import 'package:resumecraft/shared/domain/domain.dart';

AnswerEvaluation scored(int score) => AnswerEvaluation(
  relevance: score,
  clarity: score,
  confidence: score,
  completeness: score,
  score: score,
  wentWell: const [],
  toImprove: const [],
);

const main1 = InterviewQuestion(
  id: 'q1',
  text: 'Tell me about a project.',
  type: InterviewQuestionType.behavioral,
);
const follow = InterviewQuestion(
  id: 'q1-f',
  text: 'What was the result?',
  type: InterviewQuestionType.behavioral,
  isFollowUp: true,
);

void main() {
  const engine = AdaptiveInterview();

  test('a weak answer to a main question gets a follow-up, a strong one does not', () {
    expect(
      engine.shouldFollowUp(question: main1, evaluation: scored(60), followUpsSoFar: 0),
      isTrue,
    );
    expect(
      engine.shouldFollowUp(question: main1, evaluation: scored(90), followUpsSoFar: 0),
      isFalse,
    );
  });

  test('no follow-up on a follow-up, and at most two per session', () {
    expect(
      engine.shouldFollowUp(question: follow, evaluation: scored(40), followUpsSoFar: 0),
      isFalse,
    );
    expect(
      engine.shouldFollowUp(question: main1, evaluation: scored(40), followUpsSoFar: 2),
      isFalse,
    );
  });

  test('the follow-up is asked right after its question', () {
    const q2 = InterviewQuestion(id: 'q2', text: 'Why us?', type: InterviewQuestionType.general);
    final qs = engine.withFollowUp(const [main1, q2], 0, follow);
    expect([for (final q in qs) q.id], ['q1', 'q1-f', 'q2']);
  });

  test('the session score is the average of the scored answers', () {
    expect(engine.overallScore([scored(80), scored(60)]), 70);
    expect(engine.overallScore(const []), 0);
  });
}
