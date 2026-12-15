import 'dart:async';
import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/features/ai/data/ai_text_generator.dart';
import 'package:resumecraft/features/ai/data/checked_ai_service.dart';
import 'package:resumecraft/features/ai/data/fake_ai_service.dart';
import 'package:resumecraft/features/ai/data/firebase_ai_service.dart';
import 'package:resumecraft/features/ai/domain/fabrication_checker.dart';
import 'package:resumecraft/features/ai/presentation/views/ai_consent_screen.dart';
import 'package:resumecraft/features/ai/prompts/prompt_registry.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/shared/data/sample/sample_jobs.dart';
import 'package:resumecraft/shared/data/sample/sample_resumes.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

/// Scripted model replies for testing the real service offline.
class ScriptedGenerator implements AiTextGenerator {
  ScriptedGenerator(this.replies);

  final List<Object? Function()> replies;
  int calls = 0;

  @override
  Future<String?> generateJson(String prompt, Schema schema) async {
    final r = replies[calls < replies.length ? calls : replies.length - 1]();
    calls++;
    if (r is Future<String?>) return r;
    if (r is Exception) throw r;
    return r as String?;
  }
}

FirebaseAiService service(ScriptedGenerator g) =>
    FirebaseAiService(g, timeout: const Duration(milliseconds: 50), retryDelay: Duration.zero);

void main() {
  final resume = sampleResumes('u', DateTime(2026)).first;

  group('FabricationChecker', () {
    test('flags new numbers, names, dates and degrees', () {
      final flags = FabricationChecker.check(
        source: 'managed social media accounts for a small company',
        output:
            'Managed social media for Acme Corp, growing followers by 40% since March 2021 with an MBA.',
      );
      final texts = flags.map((f) => f.text).toSet();
      expect(texts, containsAll(['40%', 'March', '2021', 'MBA', 'Acme', 'Corp']));
    });

    test('does not flag words the user wrote or bracketed gaps', () {
      final flags = FabricationChecker.check(
        source: 'I worked at Northwind Studio in 2023 and designed screens',
        output: 'Designed screens at Northwind Studio in 2023. [Add a measurable result]',
      );
      expect(flags, isEmpty);
    });
  });

  group('FirebaseAiService (offline, scripted replies)', () {
    test('valid JSON becomes a validated result', () async {
      final g = ScriptedGenerator([
        () => jsonEncode({'text': 'Designed screens.', 'notes': ''}),
      ]);
      final r = await service(g).rewriteText('designed screens');
      expect(r.unwrap().suggestion, 'Designed screens.');
      expect(g.calls, 1);
    });

    test('invalid JSON is retried, then reported', () async {
      final g = ScriptedGenerator([() => 'not json']);
      final r = await service(g).correctGrammar('x');
      expect(r.failureOrNull?.kind, FailureKind.invalidResponse);
      expect(g.calls, 3);
    });

    test('empty reply is reported as empty', () async {
      final g = ScriptedGenerator([() => '']);
      final r = await service(g).correctGrammar('x');
      expect(r.failureOrNull?.kind, FailureKind.emptyResponse);
    });

    test('out-of-range scores are rejected', () async {
      final g = ScriptedGenerator([
        () => jsonEncode({'score': 140, 'summary': 'x'}),
      ]);
      final r = await service(g).analyzeResume(resume);
      expect(r.failureOrNull?.kind, FailureKind.invalidResponse);
    });

    test('timeouts are retried and reported', () async {
      final g = ScriptedGenerator([() => Completer<String?>().future]);
      final r = await service(g).correctGrammar('x');
      expect(r.failureOrNull?.kind, FailureKind.timeout);
      expect(g.calls, 3);
    });

    test('quota errors are not retried', () async {
      final g = ScriptedGenerator([() => QuotaExceeded('quota')]);
      final r = await service(g).correctGrammar('x');
      expect(r.failureOrNull?.kind, FailureKind.quota);
      expect(g.calls, 1);
    });

    test('compatibility keeps only skills from the job requirements', () async {
      final job = sampleJobs[1];
      final g = ScriptedGenerator([
        () => jsonEncode({
          'score': 70,
          'summary': 'Good',
          'matchedSkills': ['Figma', 'Invented skill'],
          'missingSkills': ['Design systems', 'Rocket science'],
          'tips': ['Do a course'],
        }),
      ]);
      final c = (await service(g).analyzeCompatibility(resume, job)).unwrap();
      expect(c.matchedSkills, ['Figma']);
      expect(c.missingSkills, ['Design systems']);
    });

    test('every prompt has a unique versioned key', () {
      final keys = Prompts.all.map((p) => p.key).toSet();
      expect(keys.length, Prompts.all.length);
      expect(Prompts.rewriteText.render({'text': 'abc', 'context': 'c'}), contains('abc'));
    });
  });

  group('CheckedAiService', () {
    final checked = CheckedAiService(FakeAiService(latency: Duration.zero));

    test('sample compatibility matches and misses only real requirements', () async {
      final job =
          sampleJobs[1]; // UI/UX Designer: Figma, User research, Prototyping, Design systems
      final c = (await checked.analyzeCompatibility(resume, job)).unwrap();
      expect(c.score, 100);
      final dev = (await checked.analyzeCompatibility(resume, sampleJobs[0])).unwrap();
      expect(dev.missingSkills, contains('Flutter'));
      expect(dev.missingSkills.every(sampleJobs[0].requirements.contains), isTrue);
      expect(dev.score, lessThan(50));
    });

    test('rewrite of plain text produces no fabrication flags', () async {
      final s = (await checked.rewriteText('i made screens for the shop app')).unwrap();
      expect(s.flags, isEmpty);
    });
  });

  testWidgets('consent screen saves consent on the profile', (tester) async {
    final c = await pumpScreen(tester, const AiConsentScreen());
    await signInSample(c);
    await tester.pumpAndSettle();
    expect(find.text('How AI uses your resume'), findsOneWidget);
    expect(c.read(currentProfileProvider).value?.hasAiConsent, isFalse);
    await tester.ensureVisible(find.byKey(const Key('ai_consent_agree')));
    await tester.tap(find.byKey(const Key('ai_consent_agree')));
    await tester.pumpAndSettle();
    expect(c.read(currentProfileProvider).value?.hasAiConsent, isTrue);
  });
}
