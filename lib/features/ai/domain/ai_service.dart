import '../../../shared/domain/domain.dart';
import 'ai_models.dart';

/// The single entry point for every AI feature (Task 1.3).
///
/// Rules every implementation follows:
/// - Only improve information the user supplied. Never invent qualifications,
///   degrees, employers, dates, achievements, metrics or experience.
/// - Leave a marked gap such as "[add a result]" when information is missing.
/// - Return typed failures instead of throwing.
abstract interface class AiService {
  /// True for the offline sample engine; the UI then shows "Sample AI result".
  bool get isSample;

  /// Scores a resume out of 100 with strengths, weaknesses and recommendations.
  Future<Result<ResumeAnalysis>> analyzeResume(Resume resume);

  /// Rewrites poorly written text in a professional tone.
  Future<Result<TextSuggestion>> rewriteText(String text, {String context = ''});

  /// Corrects grammar and spelling without changing meaning.
  Future<Result<TextSuggestion>> correctGrammar(String text);

  /// Turns the user's rough notes about a role into a professional description.
  Future<Result<TextSuggestion>> generateDescription({
    required String role,
    required String company,
    required String notes,
  });

  /// Suggests skills that the user's own experience text supports.
  Future<Result<List<SkillSuggestion>>> suggestSkills(Resume resume);

  /// Organizes a spoken description into resume sections.
  Future<Result<VoiceResumeDraft>> structureVoiceTranscript(String transcript);

  /// Behavioral, technical and general questions for a role.
  Future<Result<List<InterviewQuestion>>> generateInterviewQuestions({
    required String jobTitle,
    required InterviewCategory category,
    Resume? resume,
    Job? job,
    int count = 5,
  });

  /// A follow-up that adapts to the previous answer, or null when the
  /// answer needs no follow-up.
  Future<Result<InterviewQuestion?>> generateFollowUpQuestion({
    required InterviewQuestion question,
    required String answer,
    required AnswerEvaluation evaluation,
    required String jobTitle,
  });

  /// A short, professional follow-up message for a tracked application,
  /// using only the facts in [application] and the user's name.
  Future<Result<TextSuggestion>> generateFollowUpMessage({
    required JobApplication application,
    required String userName,
  });

  /// Scores one answer on relevance, clarity, confidence language and completeness.
  Future<Result<AnswerEvaluation>> evaluateAnswer({
    required InterviewQuestion question,
    required String answer,
    required String jobTitle,
    Resume? resume,
  });

  /// Final performance report for a finished session.
  Future<Result<InterviewReport>> summarizeInterview(InterviewSession session);

  /// Compares a resume with a job: score, matched and missing skills, tips.
  Future<Result<CompatibilityResult>> analyzeCompatibility(Resume resume, Job job);

  /// One request for the top recommended jobs: "why this fits you" and
  /// "what to learn next" for each (Task 4.4).
  Future<Result<List<MatchExplanation>>> explainMatches(
    Resume resume,
    List<MatchToExplain> matches,
  );

  /// Turns OCR text from a scanned resume into resume sections, marking
  /// fields it is unsure about. Only uses text that is actually present.
  Future<Result<ParsedResume>> parseResumeText(String text);

  /// A professionally rewritten version of [resume] that keeps every fact.
  Future<Result<Resume>> rewriteResume(Resume resume);

  /// Applies an analysis's [suggestions] to [resume] (wording, structure,
  /// bullets and summary only) and returns the revision for review.
  /// Suggestions that need new facts become "[add ...]" gaps.
  Future<Result<ResumeRevision>> applySuggestions(Resume resume, List<String> suggestions);
}
