import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/foundation.dart';

import '../../../core/config/app_config.dart';
import '../../../shared/domain/domain.dart';
import '../domain/ai_models.dart';
import '../domain/ai_service.dart';
import '../prompts/ai_schemas.dart';
import '../prompts/prompt_registry.dart';
import 'ai_json.dart';
import 'ai_text_generator.dart';

/// Real `AiService` using Gemini through Firebase AI Logic.
///
/// Every call uses a versioned prompt, asks for JSON with a schema, validates
/// the reply before returning it, retries temporary failures, and converts
/// every error into a typed [Failure]. Resume contents are never logged.
class FirebaseAiService implements AiService {
  FirebaseAiService(
    this._generator, {
    Duration? timeout,
    this.maxAttempts = 3,
    this.retryDelay = const Duration(milliseconds: 800),
  }) : _timeout = timeout ?? const Duration(seconds: AppConfig.aiTimeoutSeconds);

  final AiTextGenerator _generator;
  final Duration _timeout;
  final int maxAttempts;
  final Duration retryDelay;

  @override
  bool get isSample => false;

  /// Maps any error from the SDK, network or validation to a [Failure].
  static Failure mapError(Object e) => switch (e) {
    Failure() => e,
    TimeoutException() => const Failure.timeout(
      'The AI took too long to answer. Please try again.',
    ),
    SocketException() => const Failure.offline('You are offline. AI features need a connection.'),
    QuotaExceeded() => const Failure(
      FailureKind.quota,
      'The AI usage limit has been reached for now. Please try again later.',
    ),
    ServiceApiNotEnabled() || InvalidApiKey() => const Failure(
      FailureKind.notConfigured,
      'AI is not set up for this app yet. See docs/setup.md (Firebase AI Logic).',
    ),
    // The SDK fetches an App Check token before every request; if that fails
    // (e.g. an unregistered debug token) the App Check plugin throws this.
    FirebaseException(plugin: 'firebase_app_check') => const Failure(
      FailureKind.notConfigured,
      kReleaseMode
          ? 'This app could not be verified, so AI is unavailable. Please try again later.'
          : 'App Check rejected this device, so the AI request was not sent. Register '
                'the App Check debug token from logcat in the Firebase console '
                '(Security > App Check > Apps > Manage debug tokens).',
    ),
    UnsupportedUserLocation() => const Failure(
      FailureKind.notConfigured,
      'AI is not available in your region.',
    ),
    // Google decides free-tier eligibility per Cloud project; retrying won't help.
    ServerException(:final message)
        when message.toLowerCase().contains('free tier') ||
            message.toLowerCase().contains('billing') =>
      const Failure(
        FailureKind.notConfigured,
        'AI is not available for this app\'s Firebase project: Google requires billing '
        'for the Gemini API on this project.',
      ),
    ServerException(:final message) when message.toLowerCase().contains('safety') => const Failure(
      FailureKind.invalidResponse,
      'The AI declined to answer this request.',
    ),
    FirebaseAIException() => const Failure.network(
      'The AI service had a problem. Please try again.',
    ),
    _ => Failure(FailureKind.unknown, 'Something went wrong with the AI request.', cause: e),
  };

  static bool _retryable(Failure f) =>
      f.kind == FailureKind.timeout ||
      f.kind == FailureKind.network ||
      f.kind == FailureKind.invalidResponse ||
      f.kind == FailureKind.emptyResponse;

  /// Runs one prompt with timeout, validation and retries with backoff.
  Future<Result<T>> _call<T>(
    PromptTemplate template,
    Map<String, String> values,
    Schema schema,
    T Function(Map<String, Object?> json) parse, {
    int? attempts,
  }) async {
    final prompt = template.render(values);
    final maxAttempts = attempts ?? this.maxAttempts;
    Failure? last;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      String? raw;
      try {
        raw = await _generator.generateJson(prompt, schema).timeout(_timeout);
        return Result.ok(parse(AiJson.decode(raw)));
      } catch (e, st) {
        // Debug/profile only: show the real error (never the prompt or resume).
        if (!kReleaseMode) {
          debugPrint(
            'FirebaseAiService[${template.key}] attempt $attempt/$maxAttempts '
            'failed: ${e.runtimeType}: $e'
            '${raw == null ? '' : '\nreply shape: ${_shape(raw)}'}\n$st',
          );
        }
        last = mapError(e);
        if (!_retryable(last) || attempt == maxAttempts) break;
        await Future<void>.delayed(retryDelay * attempt);
      }
    }
    return Result.err(last!);
  }

  /// Keys and list sizes of a reply, without its text (for debug logs only).
  static String _shape(String raw) {
    Object? describe(Object? v) => switch (v) {
      Map() => {for (final e in v.entries) e.key: describe(e.value)},
      List() => 'list(${v.length})${v.isEmpty ? '' : ' of ${describe(v.first)}'}',
      String() => 'text',
      _ => v.runtimeType.toString(),
    };
    try {
      return '${describe(jsonDecode(raw))}';
    } on FormatException {
      return 'not JSON (${raw.length} chars)';
    }
  }

  static String _resume(Resume? r) => r == null ? '(none)' : r.plainText;

  @override
  Future<Result<ResumeAnalysis>> analyzeResume(Resume resume) => _call(
    Prompts.analyzeResume,
    {'resume': _resume(resume)},
    AiSchemas.analysis,
    AiJson.analysis,
  );

  @override
  Future<Result<TextSuggestion>> rewriteText(String text, {String context = ''}) => _call(
    Prompts.rewriteText,
    {'text': text, 'context': context},
    AiSchemas.textSuggestion,
    (m) => AiJson.suggestion(text, m),
  );

  @override
  Future<Result<TextSuggestion>> correctGrammar(String text) => _call(
    Prompts.correctGrammar,
    {'text': text},
    AiSchemas.textSuggestion,
    (m) => AiJson.suggestion(text, m),
  );

  @override
  Future<Result<TextSuggestion>> generateDescription({
    required String role,
    required String company,
    required String notes,
  }) => _call(
    Prompts.generateDescription,
    {'role': role, 'company': company, 'notes': notes},
    AiSchemas.textSuggestion,
    (m) => AiJson.suggestion(notes, m),
  );

  @override
  Future<Result<List<SkillSuggestion>>> suggestSkills(Resume resume) => _call(
    Prompts.suggestSkills,
    {'resume': _resume(resume), 'skills': resume.skills.join(', ')},
    AiSchemas.skills,
    AiJson.skills,
  );

  @override
  Future<Result<VoiceResumeDraft>> structureVoiceTranscript(String transcript) => _call(
    Prompts.structureVoice,
    {'transcript': transcript},
    AiSchemas.voice,
    (m) => AiJson.voice(transcript, m),
  );

  @override
  Future<Result<List<InterviewQuestion>>> generateInterviewQuestions({
    required String jobTitle,
    required InterviewCategory category,
    Resume? resume,
    Job? job,
    int count = 5,
  }) => _call(
    Prompts.interviewQuestionsV2,
    {
      'jobTitle': jobTitle,
      'category': category.label,
      'count': '$count',
      'requirements': job?.requirements.join('; ') ?? '(none)',
      'resume': _resume(resume),
    },
    AiSchemas.questions,
    (m) => AiJson.questions(m).take(count).toList(),
  );

  @override
  Future<Result<AnswerEvaluation>> evaluateAnswer({
    required InterviewQuestion question,
    required String answer,
    required String jobTitle,
    Resume? resume,
  }) => _call(
    Prompts.evaluateAnswer,
    {'jobTitle': jobTitle, 'question': question.text, 'answer': answer, 'resume': _resume(resume)},
    AiSchemas.evaluation,
    AiJson.evaluation,
  );

  @override
  Future<Result<InterviewReport>> summarizeInterview(InterviewSession session) => _call(
    Prompts.summarizeInterview,
    {'session': jsonEncode(session.toMap())},
    AiSchemas.report,
    AiJson.report,
  );

  @override
  Future<Result<InterviewQuestion?>> generateFollowUpQuestion({
    required InterviewQuestion question,
    required String answer,
    required AnswerEvaluation evaluation,
    required String jobTitle,
  }) => _call(
    Prompts.followUpQuestion,
    {'jobTitle': jobTitle, 'question': question.text, 'answer': answer},
    AiSchemas.followUp,
    (m) {
      final t = (m['text'] as String?)?.trim() ?? '';
      return t.isEmpty
          ? null
          : InterviewQuestion(
              id: '${question.id}-f',
              text: t,
              type: question.type,
              isFollowUp: true,
            );
    },
  );

  @override
  Future<Result<TextSuggestion>> generateFollowUpMessage({
    required JobApplication application,
    required String userName,
  }) {
    String d(DateTime? x) => x == null ? '(not given)' : x.toIso8601String().substring(0, 10);
    return _call(
      Prompts.followUpMessage,
      {
        'jobTitle': application.jobSnapshot.title,
        'company': application.jobSnapshot.company,
        'applied': d(application.applicationDate),
        'interview': d(application.interviewDate),
        'status': application.status.label,
        'notes': application.notes.isEmpty ? '(none)' : application.notes,
        'name': userName,
      },
      AiSchemas.textSuggestion,
      (m) => AiJson.suggestion('', m),
    );
  }

  @override
  Future<Result<ParsedResume>> parseResumeText(String text) => _call(
    Prompts.parseResume,
    {'text': text},
    AiSchemas.parsedResume,
    (m) => AiJson.parsed(text, m),
  );

  @override
  Future<Result<Resume>> rewriteResume(Resume resume) => _call(
    Prompts.rewriteResumeV2,
    {'resume': _numberedResume(resume)},
    AiSchemas.revisedResume,
    (m) => AiJson.revised(resume, m),
  );

  /// The resume as JSON with every job and project numbered, so the reply
  /// (AiSchemas.revisedResume) can be matched back by "index".
  static String _numberedResume(Resume r) => jsonEncode({
    'jobTitle': r.personalInformation.jobTitle,
    'summary': r.personalInformation.summary,
    'experience': [
      for (final (i, e) in r.experience.indexed)
        {'index': i, 'role': e.role, 'company': e.company, 'description': e.description},
    ],
    'projects': [
      for (final (i, p) in r.projects.indexed)
        {'index': i, 'name': p.name, 'description': p.description},
    ],
    'skills': r.skills,
  });

  /// One request per tap (no retries): free Gemini quota is per minute and per day.
  @override
  Future<Result<ResumeRevision>> applySuggestions(Resume resume, List<String> suggestions) => _call(
    Prompts.applySuggestionsV2,
    {'suggestions': suggestions.map((s) => '- $s').join('\n'), 'resume': _numberedResume(resume)},
    AiSchemas.revisedResume,
    (m) => ResumeRevision(original: resume, revised: AiJson.revised(resume, m)),
    attempts: 1,
  );

  @override
  Future<Result<List<MatchExplanation>>> explainMatches(
    Resume resume,
    List<MatchToExplain> matches,
  ) => _call(
    Prompts.explainMatches,
    {
      'jobs': [
        for (final m in matches)
          '- jobId: ${m.job.jobId}; ${m.job.title} at ${m.job.company}; '
              'requirements: ${m.job.requirements.join(', ')}; '
              'matched: ${m.matched.join(', ')}; missing: ${m.missing.join(', ')}',
      ].join('\n'),
      'resume': _resume(resume),
    },
    AiSchemas.explanations,
    (m) => AiJson.explanations(m, {for (final x in matches) x.job.jobId}),
  );

  @override
  Future<Result<CompatibilityResult>> analyzeCompatibility(Resume resume, Job job) => _call(
    Prompts.compatibility,
    {
      'job': '${job.title} at ${job.company}. ${job.description}',
      'requirements': job.requirements.join('; '),
      'resume': _resume(resume),
    },
    AiSchemas.compatibility,
    (m) => AiJson.compatibility(m, job),
  );
}
