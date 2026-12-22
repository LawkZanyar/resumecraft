import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../../shared/domain/domain.dart';
import '../../../ai/data/ai_providers.dart';
import '../../../ai/domain/ai_models.dart';
import '../../../auth/data/account_providers.dart';
import '../../data/interview_providers.dart';
import '../../domain/adaptive_interview.dart';

final interviewSessionsProvider = StreamProvider.autoDispose<List<InterviewSession>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(interviewRepositoryProvider).watchSessions(uid);
});

enum InterviewStage { answering, evaluating, feedback, summarizing, done }

class InterviewState {
  const InterviewState({
    required this.session,
    required this.index,
    required this.stage,
    this.resume,
    this.job,
    this.followUps = 0,
    this.error,
  });

  final InterviewSession session;
  final int index;
  final InterviewStage stage;
  final Resume? resume;
  final Job? job;
  final int followUps;
  final String? error;

  InterviewQuestion get question => session.questions[index];
  bool get isLast => index >= session.questions.length - 1;
  AnswerEvaluation? get currentEvaluation =>
      session.answers.where((a) => a.questionId == question.id).firstOrNull?.evaluation;

  InterviewState copyWith({
    InterviewSession? session,
    int? index,
    InterviewStage? stage,
    int? followUps,
    String? error,
  }) => InterviewState(
    session: session ?? this.session,
    index: index ?? this.index,
    stage: stage ?? this.stage,
    resume: resume,
    job: job,
    followUps: followUps ?? this.followUps,
    error: error,
  );
}

/// ViewModel of a practice interview: questions, answers, feedback and
/// report. [AdaptiveInterview] decides when a weak answer gets a follow-up.
class InterviewViewModel extends Notifier<InterviewState?> {
  static const engine = AdaptiveInterview();

  @override
  InterviewState? build() => null;

  /// Generates questions and starts a session. Returns an error message or null.
  Future<String?> start({
    required String jobTitle,
    required InterviewCategory category,
    Resume? resume,
    Job? job,
    int count = 5,
  }) async {
    final result = await ref
        .read(aiServiceProvider)
        .generateInterviewQuestions(
          jobTitle: jobTitle,
          category: category,
          resume: resume,
          job: job,
          count: count,
        );
    return result.when(
      ok: (questions) {
        state = InterviewState(
          session: InterviewSession(
            sessionId: ref.read(uuidProvider).v4(),
            userId: ref.read(currentUserIdProvider) ?? '',
            jobTitle: jobTitle,
            category: category.label,
            questions: questions,
            createdAt: DateTime.now(),
          ),
          index: 0,
          stage: InterviewStage.answering,
          resume: resume,
          job: job,
        );
        return null;
      },
      err: (f) => f.message,
    );
  }

  Future<void> submitAnswer(String text) async {
    final s = state;
    if (s == null) return;
    state = s.copyWith(stage: InterviewStage.evaluating);
    final result = await ref
        .read(aiServiceProvider)
        .evaluateAnswer(
          question: s.question,
          answer: text,
          jobTitle: s.session.jobTitle,
          resume: s.resume,
        );
    var current = state;
    if (current == null) return;
    // Adapt: a weak answer gets a follow-up question (Task 4.3).
    final eval = result.valueOrNull;
    if (eval != null &&
        engine.shouldFollowUp(
          question: s.question,
          evaluation: eval,
          followUpsSoFar: current.followUps,
        )) {
      final follow = await ref
          .read(aiServiceProvider)
          .generateFollowUpQuestion(
            question: s.question,
            answer: text,
            evaluation: eval,
            jobTitle: s.session.jobTitle,
          );
      final q = follow.valueOrNull;
      current = state;
      if (current == null) return;
      if (q != null) {
        final qs = engine.withFollowUp(current.session.questions, current.index, q);
        current = current.copyWith(
          session: current.session.copyWith(questions: qs),
          followUps: current.followUps + 1,
          stage: current.stage,
        );
      }
    }
    final now = current;
    state = result.when(
      ok: (eval) => now.copyWith(
        stage: InterviewStage.feedback,
        session: now.session.copyWith(
          answers: [
            ...now.session.answers.where((a) => a.questionId != s.question.id),
            InterviewAnswer(questionId: s.question.id, text: text, evaluation: eval),
          ],
        ),
      ),
      err: (f) => now.copyWith(stage: InterviewStage.answering, error: f.message),
    );
  }

  Future<void> next() async {
    final s = state;
    if (s == null) return;
    if (!s.isLast) {
      state = s.copyWith(index: s.index + 1, stage: InterviewStage.answering);
      return;
    }
    await finish();
  }

  Future<void> finish() async {
    final s = state;
    if (s == null) return;
    state = s.copyWith(stage: InterviewStage.summarizing);
    final report = await ref.read(aiServiceProvider).summarizeInterview(s.session);
    final overall = engine.overallScore(
      s.session.answers.map((a) => a.evaluation).whereType<AnswerEvaluation>(),
    );
    final done = s.session.copyWith(
      evaluation:
          report.valueOrNull ??
          const InterviewReport(summary: 'The report could not be generated.'),
      overallScore: overall,
    );
    await ref.read(interviewRepositoryProvider).saveSession(done);
    state = s.copyWith(session: done, stage: InterviewStage.done);
  }

  void reset() => state = null;
}

final interviewControllerProvider = NotifierProvider<InterviewViewModel, InterviewState?>(
  InterviewViewModel.new,
);
