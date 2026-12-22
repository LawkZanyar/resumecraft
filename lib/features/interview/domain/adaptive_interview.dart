import '../../../shared/domain/domain.dart';

/// Rules of the adaptive practice interview (Task 4.3), without AI or
/// Flutter so they can be tested on their own.
///
/// After each main question the answer is scored. A weak answer (below
/// [followUpBelow]) gets one follow-up question, asked right after it, as
/// long as fewer than [maxFollowUps] follow-ups were asked in the session.
/// The AI writes the follow-up text; it may still decide none is needed.
class AdaptiveInterview {
  const AdaptiveInterview({this.maxFollowUps = 2, this.followUpBelow = 85});

  final int maxFollowUps;
  final int followUpBelow;

  bool shouldFollowUp({
    required InterviewQuestion question,
    required AnswerEvaluation evaluation,
    required int followUpsSoFar,
  }) => !question.isFollowUp && followUpsSoFar < maxFollowUps && evaluation.score < followUpBelow;

  /// [questions] with [followUp] inserted after the question at [index].
  List<InterviewQuestion> withFollowUp(
    List<InterviewQuestion> questions,
    int index,
    InterviewQuestion followUp,
  ) => [...questions]..insert(index + 1, followUp);

  /// The session score: the average of the scored answers, 0 when none.
  int overallScore(Iterable<AnswerEvaluation> evaluations) {
    final list = evaluations.toList();
    if (list.isEmpty) return 0;
    return list.fold<int>(0, (n, e) => n + e.score) ~/ list.length;
  }
}
