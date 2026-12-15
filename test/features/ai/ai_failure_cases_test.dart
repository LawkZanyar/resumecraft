import 'dart:async';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/features/ai/data/ai_text_generator.dart';
import 'package:resumecraft/features/ai/data/checked_ai_service.dart';
import 'package:resumecraft/features/ai/data/fake_ai_service.dart';
import 'package:resumecraft/features/ai/data/firebase_ai_service.dart';
import 'package:resumecraft/features/ai/domain/ai_models.dart';
import 'package:resumecraft/features/ai/domain/ai_service.dart';
import 'package:resumecraft/shared/data/sample/sample_jobs.dart';
import 'package:resumecraft/shared/data/sample/sample_resumes.dart';
import 'package:resumecraft/shared/domain/domain.dart';

/// Always fails (or replies) the same way, for every prompt.
class ScriptedGenerator implements AiTextGenerator {
  ScriptedGenerator(this.reply);
  final FutureOr<String?> Function() reply;
  int calls = 0;

  @override
  Future<String?> generateJson(String prompt, Schema schema) async {
    calls++;
    return reply();
  }
}

final resume = sampleResumes('u', DateTime(2026)).first;
final job = sampleJobs[1];
final application = JobApplication(
  applicationId: 'a1',
  userId: 'u',
  jobId: job.jobId,
  jobSnapshot: job,
  status: ApplicationStatus.applied,
  applicationDate: DateTime(2026, 11, 3),
  createdAt: DateTime(2026, 11, 3),
);
const question = InterviewQuestion(
  id: 'q1',
  text: 'Tell me about a deadline.',
  type: InterviewQuestionType.behavioral,
);
const evaluation = AnswerEvaluation(
  relevance: 5,
  clarity: 5,
  confidence: 5,
  completeness: 3,
  score: 45,
);

/// Every AiService method, called with valid inputs.
Map<String, Future<Result<Object?>> Function(AiService ai)> calls = {
  'analyzeResume': (ai) => ai.analyzeResume(resume),
  'rewriteText': (ai) => ai.rewriteText('made screens'),
  'correctGrammar': (ai) => ai.correctGrammar('i made screens'),
  'generateDescription': (ai) =>
      ai.generateDescription(role: 'Dev', company: 'Co', notes: 'built apps'),
  'suggestSkills': (ai) => ai.suggestSkills(resume),
  'structureVoiceTranscript': (ai) => ai.structureVoiceTranscript('I worked at a shop.'),
  'generateInterviewQuestions': (ai) =>
      ai.generateInterviewQuestions(jobTitle: 'Dev', category: InterviewCategory.general),
  'evaluateAnswer': (ai) =>
      ai.evaluateAnswer(question: question, answer: 'I did it.', jobTitle: 'Dev'),
  'generateFollowUpQuestion': (ai) => ai.generateFollowUpQuestion(
    question: question,
    answer: 'I did it.',
    evaluation: evaluation,
    jobTitle: 'Dev',
  ),
  'summarizeInterview': (ai) => ai.summarizeInterview(
    InterviewSession(sessionId: 's', userId: 'u', jobTitle: 'Dev', createdAt: DateTime(2026)),
  ),
  'analyzeCompatibility': (ai) => ai.analyzeCompatibility(resume, job),
  'parseResumeText': (ai) =>
      ai.parseResumeText('Sara Ahmed\nEXPERIENCE\nDesigner at Co\n2020 - 2021'),
  'rewriteResume': (ai) => ai.rewriteResume(resume),
  'applySuggestions': (ai) => ai.applySuggestions(resume, ['Use action verbs']),
  'generateFollowUpMessage': (ai) =>
      ai.generateFollowUpMessage(application: application, userName: 'Sara'),
};

FirebaseAiService service(ScriptedGenerator g) =>
    FirebaseAiService(g, timeout: const Duration(milliseconds: 30), retryDelay: Duration.zero);

void main() {
  // Task 4.7: every AI feature handles every failure without crashing.
  final cases = <String, (FutureOr<String?> Function(), FailureKind, int)>{
    'timeout': (() => Completer<String?>().future, FailureKind.timeout, 3),
    'offline': (() => throw const SocketException('offline'), FailureKind.offline, 1),
    'quota': (() => throw QuotaExceeded('quota'), FailureKind.quota, 1),
    'invalid JSON': (() => '{not json', FailureKind.invalidResponse, 3),
    'empty response': (() => '', FailureKind.emptyResponse, 3),
    'not configured': (() => throw ServiceApiNotEnabled('off'), FailureKind.notConfigured, 1),
    'free tier unavailable': (
      () => throw ServerException(
        'The Gemini API free tier is not available for this project. To use the Gemini API, '
        'please set up billing to upgrade to the paid tier.',
      ),
      FailureKind.notConfigured,
      1,
    ),
    'App Check rejected': (
      () => throw FirebaseException(
        plugin: 'firebase_app_check',
        message: 'code: 403 body: App attestation failed.',
      ),
      FailureKind.notConfigured,
      1,
    ),
  };

  for (final c in cases.entries) {
    group('${c.key}:', () {
      for (final call in calls.entries) {
        test('${call.key} returns a typed ${c.value.$2.name} failure', () async {
          final g = ScriptedGenerator(c.value.$1);
          final r = await call.value(CheckedAiService(service(g)));
          expect(r.isOk, isFalse);
          expect(r.failureOrNull!.kind, c.value.$2);
          expect(r.failureOrNull!.message, isNotEmpty);
          // applySuggestions sends exactly one request per tap (free-tier limits).
          final expected = call.key == 'applySuggestions' ? 1 : c.value.$3;
          expect(g.calls, expected, reason: 'retry policy');
        });
      }
    });
  }

  group('fabrication', () {
    test('invented facts in a rewrite are flagged', () async {
      final g = ScriptedGenerator(() => '{"text": "Led a team of 12 at Google in 2019."}');
      final s = (await CheckedAiService(service(g)).rewriteText('led a team')).unwrap();
      expect(s.flags.map((f) => f.text), containsAll(['12', 'Google', '2019']));
    });

    test('invented facts in a full rewrite are reverted to the original', () async {
      final g = ScriptedGenerator(
        () =>
            '{"summary": "Award-winning designer at Apple since 2015.",'
            ' "experience": [{"index": 0, "bullets": ["Designed 40 apps"]},'
            ' {"index": 1, "bullets": ["Made screens"]}],'
            ' "projects": [{"index": 0, "bullets": ["Redesigned booking"]}]}',
      );
      final r = (await CheckedAiService(service(g)).rewriteResume(resume)).unwrap();
      expect(r.personalInformation.summary, resume.personalInformation.summary);
      expect(r.experience.first.description, resume.experience.first.description);
    });

    test('follow-up message invents nothing in the sample engine', () async {
      final ai = CheckedAiService(FakeAiService(latency: Duration.zero));
      final m = (await ai.generateFollowUpMessage(
        application: application,
        userName: 'Sara Ahmed',
      )).unwrap();
      expect(m.suggestion, contains('UI/UX Designer'));
      expect(m.suggestion, contains('Northwind Studio (Sample)'));
      expect(m.suggestion, contains('Sara Ahmed'));
      expect(m.suggestion, contains('3 November 2026'));
      expect(m.flags.map((f) => f.text), isEmpty);
    });

    test('a model reply that invents an interview date is flagged', () async {
      final g = ScriptedGenerator(
        () => '{"text": "Dear Hiring Team, thank you for our interview on 12 December 2026."}',
      );
      final m = (await CheckedAiService(
        service(g),
      ).generateFollowUpMessage(application: application, userName: 'Sara')).unwrap();
      expect(m.flags.map((f) => f.text), containsAll(['12', 'December']));
    });
  });

  group('adaptive interview', () {
    final ai = FakeAiService(latency: Duration.zero);

    test('short or result-less answers get a follow-up, strong ones do not', () async {
      final short = (await ai.generateFollowUpQuestion(
        question: question,
        answer: 'I worked hard.',
        evaluation: evaluation,
        jobTitle: 'Dev',
      )).unwrap();
      expect(short?.isFollowUp, isTrue);
      expect(short?.text, contains('specific example'));

      const strongEval = AnswerEvaluation(
        relevance: 9,
        clarity: 9,
        confidence: 9,
        completeness: 9,
        score: 90,
      );
      final strong = (await ai.generateFollowUpQuestion(
        question: question,
        answer:
            'During my internship we had two days to ship a demo. I organized the tasks, built '
            'the login and tested it daily. As a result we delivered a day early and the client '
            'approved the next phase of the project with no changes.',
        evaluation: strongEval,
        jobTitle: 'Dev',
      )).unwrap();
      expect(strong, isNull);
    });

    test('questions use the tracked job requirements', () async {
      final qs = (await ai.generateInterviewQuestions(
        jobTitle: job.title,
        category: InterviewCategory.design,
        job: job,
        count: 6,
      )).unwrap();
      expect(qs.any((q) => q.text.contains('Figma')), isTrue);
    });
  });
}
