import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/features/ai/data/ai_text_generator.dart';
import 'package:resumecraft/features/ai/data/checked_ai_service.dart';
import 'package:resumecraft/features/ai/data/fake_ai_service.dart';
import 'package:resumecraft/features/ai/data/firebase_ai_service.dart';
import 'package:resumecraft/features/ai/presentation/widgets/ai_widgets.dart';
import 'package:resumecraft/features/ai/presentation/widgets/resume_revision_review.dart';
import 'package:resumecraft/features/ai/prompts/prompt_registry.dart';
import 'package:resumecraft/shared/data/sample/sample_resumes.dart';
import 'package:resumecraft/shared/domain/domain.dart';

/// Returns the same reply for every prompt and counts requests.
class OneReply implements AiTextGenerator {
  OneReply(this.reply);
  final String reply;
  int calls = 0;
  String? lastPrompt;

  @override
  Future<String?> generateJson(String prompt, Schema schema) async {
    calls++;
    lastPrompt = prompt;
    return reply;
  }
}

FirebaseAiService service(OneReply g) =>
    FirebaseAiService(g, timeout: const Duration(seconds: 1), retryDelay: Duration.zero);

void main() {
  final resume = sampleResumes('u', DateTime(2026)).first; // 2 jobs, 1 project
  const suggestions = ['Start every bullet with an action verb', 'Add metrics to your results'];

  String reply({String summary = 'Product designer focused on clear, usable screens.'}) =>
      jsonEncode({
        'summary': summary,
        'experience': [
          {
            'index': 0,
            'bullets': ['Designed the booking flow.'],
          },
          {
            'index': 1,
            'bullets': ['Built screens for the shop app.'],
          },
        ],
        'projects': [
          {
            'index': 0,
            'bullets': ['Redesigned appointment booking [add a number].'],
          },
        ],
      });

  test('prompt renders the suggestions and the resume, with a versioned key', () {
    final out = Prompts.applySuggestionsV2.render({
      'suggestions': '- Add metrics',
      'resume': '{"summary":"x"}',
    });
    expect(out, contains('- Add metrics'));
    expect(out, contains('{"summary":"x"}'));
    expect(out, contains('[add a number]'));
    expect(Prompts.all, contains(Prompts.applySuggestionsV2));
    expect(Prompts.applySuggestionsV2.key, 'applySuggestions@v2');
  });

  test('the live failure: bullets in separate items, a skipped entry and a bad index', () async {
    // Gemini split one description into several bullets; with v1's flat
    // lists this shifted entries and the whole reply was rejected.
    final g = OneReply(
      jsonEncode({
        'summary': 'Designer of clear clinic and shop apps.',
        'experience': [
          {
            'index': 0,
            'bullets': ['• Designed the booking flow.', 'Ran usability tests.', ' '],
          },
          {
            'index': 7,
            'bullets': ['Not a real entry.'],
          },
        ],
        'projects': <Object>[],
      }),
    );
    final rev = (await service(g).applySuggestions(resume, suggestions)).unwrap();
    expect(g.calls, 1);
    expect(rev.revised.experience.length, resume.experience.length);
    expect(
      rev.revised.experience[0].description,
      'Designed the booking flow.\nRan usability tests.',
    );
    expect(rev.revised.experience[1].description, resume.experience[1].description);
    expect(rev.revised.projects.single.description, resume.projects.single.description);
    expect(rev.revised.plainText, isNot(contains('Not a real entry')));
  });

  test('the real service sends the suggestions in one request', () async {
    final g = OneReply(reply());
    (await service(g).applySuggestions(resume, suggestions)).unwrap();
    expect(g.calls, 1);
    expect(g.lastPrompt, contains('- Add metrics to your results'));
    expect(g.lastPrompt, contains(resume.experience.first.company));
  });

  test('the parser keeps the same entries, in the same order', () async {
    final rev = (await service(OneReply(reply())).applySuggestions(resume, suggestions)).unwrap();
    expect(rev.revised.experience.length, resume.experience.length);
    expect(rev.revised.projects.length, resume.projects.length);
    expect(rev.revised.experience.map((e) => e.id), resume.experience.map((e) => e.id));
    expect(rev.revised.experience.first.company, resume.experience.first.company);
    expect(rev.revised.education.length, resume.education.length);
  });

  group('rewriteResume (scanner "Rewritten version")', () {
    // The sample's first job has a two-line description.
    final multiLine = jsonEncode({
      'summary': 'Product designer who builds clear clinic and shop apps.',
      'experience': [
        {
          'index': 0,
          'bullets': ['Designed the booking flow for a clinic app.', '- Ran usability tests.'],
        },
        {
          'index': 1,
          'bullets': ['Built screens for the shop app.', 'Fixed design bugs.'],
        },
      ],
      'projects': [
        {
          'index': 0,
          'bullets': ['Redesigned appointment booking.'],
        },
      ],
    });

    test('numbers entries in the request and uses prompt v2', () async {
      final g = OneReply(multiLine);
      (await service(g).rewriteResume(resume)).unwrap();
      expect(Prompts.rewriteResumeV2.key, 'rewriteResume@v2');
      expect(Prompts.all, contains(Prompts.rewriteResumeV2));
      expect(g.lastPrompt, contains('"index":1'));
      expect(g.calls, 1);
    });

    test('multi-line descriptions come back as bullets of the right entry', () async {
      expect(resume.experience.first.description, contains('\n'));
      final r = (await CheckedAiService(
        service(OneReply(multiLine)),
      ).rewriteResume(resume)).unwrap();
      expect(r.experience.length, resume.experience.length);
      expect(r.projects.length, resume.projects.length);
      expect(r.experience.map((e) => e.id), resume.experience.map((e) => e.id));
      expect(
        r.experience[0].description,
        'Designed the booking flow for a clinic app.\nRan usability tests.',
      );
      expect(r.experience[1].description, 'Built screens for the shop app.\nFixed design bugs.');
      expect(r.projects.single.description, 'Redesigned appointment booking.');
    });

    test('an entry the AI skipped keeps its original text', () async {
      final g = OneReply(
        jsonEncode({
          'summary': '',
          'experience': [
            {
              'index': 1,
              'bullets': ['Built screens for the shop app.'],
            },
          ],
          'projects': <Object>[],
        }),
      );
      final r = (await service(g).rewriteResume(resume)).unwrap();
      expect(r.personalInformation.summary, resume.personalInformation.summary);
      expect(r.experience[0].description, resume.experience[0].description);
      expect(r.experience[1].description, 'Built screens for the shop app.');
    });
  });

  test('a reply that matches nothing is rejected with a clear message, no retry', () async {
    final g = OneReply(
      jsonEncode({
        'summary': '',
        'experienceDescriptions': ['old format'],
      }),
    );
    final r = await service(g).applySuggestions(resume, suggestions);
    expect(r.failureOrNull!.kind, FailureKind.invalidResponse);
    expect(r.failureOrNull!.message, contains('did not match the sections of this resume'));
    expect(g.calls, 1);
  });

  test('the fact check flags an invented number in a changed field', () async {
    final ai = CheckedAiService(
      service(OneReply(reply(summary: 'Product designer who raised bookings by 987%.'))),
    );
    final rev = (await ai.applySuggestions(resume, suggestions)).unwrap();
    final summary = rev.changes.firstWhere((c) => c.key == 'summary');
    expect(summary.change.flags.map((f) => f.text), contains('987%'));
    // Placeholders in [brackets] are requests, not claims.
    final project = rev.changes.firstWhere((c) => c.key.startsWith('proj-'));
    expect(project.change.flags, isEmpty);
  });

  test('sample mode returns a sample revision with a gap instead of invented numbers', () async {
    final ai = CheckedAiService(FakeAiService(latency: Duration.zero));
    expect(ai.isSample, isTrue);
    final rev = (await ai.applySuggestions(resume, suggestions)).unwrap();
    expect(rev.revised.experience.length, resume.experience.length);
    expect(rev.changes, isNotEmpty);
    expect(rev.revised.experience.last.description, contains('[add a number]'));
    expect(rev.changes.expand((c) => c.change.flags), isEmpty);
  });

  test('apply keeps only the accepted fields', () async {
    final rev = (await service(OneReply(reply())).applySuggestions(resume, suggestions)).unwrap();
    final kept = rev.apply({'summary'});
    expect(kept.personalInformation.summary, rev.revised.personalInformation.summary);
    expect(kept.experience.first.description, resume.experience.first.description);
    expect(rev.apply({}).plainText, resume.plainText);
  });

  testWidgets('review: flagged fields start off, Keep changes returns the kept resume', (
    tester,
  ) async {
    final ai = CheckedAiService(
      service(OneReply(reply(summary: 'Product designer who raised bookings by 987%.'))),
    );
    final rev = (await ai.applySuggestions(resume, suggestions)).unwrap();
    Resume? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                result = await showResumeRevisionReview(context, rev, isSample: true),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(SampleAiLabel), findsOneWidget);
    expect(find.textContaining('987%', findRichText: true), findsWidgets);
    final summarySwitch = tester.widget<SwitchListTile>(
      find.byKey(const Key('revision_keep_summary')),
    );
    expect(summarySwitch.value, isFalse, reason: 'flagged change starts switched off');

    await tester.tap(find.byKey(const Key('revision_keep')));
    await tester.pumpAndSettle();
    expect(result, isNotNull);
    expect(result!.personalInformation.summary, resume.personalInformation.summary);
    expect(result!.experience.first.description, 'Designed the booking flow.');
  });
}
