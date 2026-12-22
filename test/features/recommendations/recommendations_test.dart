import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/features/ai/data/ai_providers.dart';
import 'package:resumecraft/features/ai/data/checked_ai_service.dart';
import 'package:resumecraft/features/ai/data/fake_ai_service.dart';
import 'package:resumecraft/features/ai/domain/ai_models.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/recommendations/data/recommendation_providers.dart';
import 'package:resumecraft/features/recommendations/domain/job_matcher.dart';
import 'package:resumecraft/features/recommendations/domain/skill_normalizer.dart';
import 'package:resumecraft/features/recommendations/presentation/viewmodels/recommendations_view_model.dart';
import 'package:resumecraft/features/recommendations/presentation/views/recommended_jobs_screen.dart';
import 'package:resumecraft/shared/data/sample/sample_resumes.dart';
import 'package:resumecraft/shared/domain/domain.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/test_app.dart';
import '../ai/ai_service_test.dart' show ScriptedGenerator, service;

Job job(
  String id, {
  List<String> req = const [],
  List<String> nice = const [],
  String title = 'Developer',
  String location = 'Erbil, Iraq',
}) => Job(
  jobId: id,
  title: title,
  company: 'Nova Tech HR',
  location: location,
  source: JobSource.employer,
  requirements: req,
  niceToHave: nice,
  postedAt: DateTime(2026, 12, 1),
);

Resume resume({
  List<String> skills = const [],
  String experience = '',
  String title = '',
  String location = '',
}) => Resume(
  resumeId: 'r1',
  userId: 'u1',
  title: 'Mine',
  personalInformation: PersonalInfo(fullName: 'Sara Ahmed', jobTitle: title, location: location),
  experience: [
    if (experience.isNotEmpty)
      Experience(id: 'e1', company: 'Shop', role: 'Intern', description: experience),
  ],
  skills: skills,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  group('SkillNormalizer', () {
    test('synonyms and spelling end up the same', () {
      expect(SkillNormalizer.normalize('JS'), 'javascript');
      expect(SkillNormalizer.normalize(' JavaScript '), 'javascript');
      expect(SkillNormalizer.normalize('ReactJS'), 'react');
      expect(SkillNormalizer.normalize('Postgres'), 'postgresql');
      expect(SkillNormalizer.normalize('Flutter'), 'flutter');
    });

    test('finds skills mentioned in free text, as whole words', () {
      final found = SkillNormalizer.findIn('Built the app in Flutter with a REST API and JS', [
        'Flutter',
        'REST APIs',
        'JavaScript',
        'Java',
        'Dart',
      ]);
      expect(found, {'flutter', 'rest apis', 'javascript'});
    });
  });

  group('JobMatcher', () {
    test('required skills count more than nice-to-have ones', () {
      final s = SeekerProfile.fromResume(resume(skills: ['Flutter', 'Dart']));
      final requiredOnly = JobMatcher.match(
        s,
        job('a', req: ['Flutter', 'Dart'], nice: ['Figma', 'Git']),
      );
      final niceOnly = JobMatcher.match(
        s,
        job('b', req: ['Figma', 'Git'], nice: ['Flutter', 'Dart']),
      );
      expect(requiredOnly.score, greaterThan(niceOnly.score));
      expect(requiredOnly.matched, ['Flutter', 'Dart']);
      expect(requiredOnly.missing, isEmpty);
      expect(niceOnly.matchedNice, ['Flutter', 'Dart']);
      expect(niceOnly.missing, ['Figma', 'Git']);
    });

    test('skills mentioned in experience count, synonyms included', () {
      final s = SeekerProfile.fromResume(
        resume(experience: 'Made a small shop website with JS and node.'),
      );
      final m = JobMatcher.match(s, job('a', req: ['JavaScript', 'Node.js', 'Python']));
      expect(m.matched, ['JavaScript', 'Node.js']);
      expect(m.missing, ['Python']);
    });

    test('a matching job title and city add a small bonus', () {
      final plain = SeekerProfile.fromResume(resume(skills: ['Flutter']));
      final local = SeekerProfile.fromResume(
        resume(skills: ['Flutter'], title: 'Flutter Developer', location: 'Erbil'),
      );
      final j = job('a', req: ['Flutter', 'Dart'], title: 'Mobile Developer');
      final a = JobMatcher.match(plain, j);
      final b = JobMatcher.match(local, j);
      expect(b.titleMatch && b.locationMatch, isTrue);
      expect(b.score - a.score, ((JobMatcher.titleBonus + JobMatcher.locationBonus) * 100).round());
    });

    test('ranks open jobs best first and leaves out jobs with nothing in common', () {
      final s = SeekerProfile.fromResume(resume(skills: ['Flutter', 'Dart', 'Git']));
      final ranked = JobMatcher.rank(s, [
        job('half', req: ['Flutter', 'Kotlin']),
        job('full', req: ['Flutter', 'Dart']),
        job('none', req: ['Excel']),
        job('closed', req: ['Flutter']).copyWith(status: JobStatus.closed),
      ]);
      expect(ranked.map((m) => m.job.jobId), ['full', 'half']);
      expect(ranked.first.score, greaterThan(ranked.last.score));
    });

    test('employers see applicants best match first', () {
      final j = job('a', req: ['Figma', 'User research']);
      final now = DateTime(2026);
      final [designer, developer] = sampleResumes('u', now);
      JobApplication app(String id, Resume r) => JobApplication(
        applicationId: id,
        userId: id,
        jobId: 'a',
        jobSnapshot: j,
        status: ApplicationStatus.applied,
        createdAt: now,
        resumeSnapshot: r.toMap(),
      );
      final ranked = rankApplicants(j, [app('dev', developer), app('des', designer)]);
      expect(ranked.first.$1.applicationId, 'des');
      expect(ranked.first.$2.matched, ['Figma', 'User research']);
    });
  });

  group('AI explanations', () {
    final r = resume(skills: ['Flutter', 'Dart']);
    final matches = <MatchToExplain>[
      (
        job: job('a', req: ['Flutter', 'Dart', 'Git']),
        matched: ['Flutter', 'Dart'],
        missing: ['Git'],
      ),
    ];

    test('the sample AI explains with only the matched and missing skills', () async {
      final out = (await CheckedAiService(
        FakeAiService(latency: Duration.zero),
      ).explainMatches(r, matches)).unwrap();
      expect(out.single.why, contains('Flutter and Dart'));
      expect(out.single.learnNext, contains('Git'));
      expect(out.single.flags, isEmpty);
    });

    test(
      'Gemini replies are parsed; unknown jobs are ignored; invented facts are flagged',
      () async {
        final g = ScriptedGenerator([
          () => jsonEncode({
            'items': [
              {
                'jobId': 'a',
                'why': 'You used Flutter and Dart at Google for 5 years.',
                'learnNext': 'Learn Git.',
              },
              {'jobId': 'other', 'why': 'x', 'learnNext': 'y'},
            ],
          }),
        ]);
        final out = (await CheckedAiService(service(g)).explainMatches(r, matches)).unwrap();
        expect(g.calls, 1, reason: 'one request for all top jobs');
        expect(out.map((e) => e.jobId), ['a']);
        expect(out.single.flags.map((f) => f.text), containsAll(['Google', '5']));
      },
    );
  });

  test('explanations are cached per resume and per day', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var day = DateTime(2026, 12, 14, 9);
    final cache = ExplanationCache(prefs, clock: () => day);
    await cache.save('r1', [const MatchExplanation(jobId: 'a', why: 'w', learnNext: 'l')]);
    expect(cache.load('r1')!.single.why, 'w');
    expect(cache.load('r2'), isNull);
    day = DateTime(2026, 12, 15, 9);
    expect(cache.load('r1'), isNull, reason: 'a new day asks the AI again');
  });

  testWidgets('the screen ranks jobs and explains the top 3 with one AI request', (tester) async {
    var calls = 0;
    final ai = _CountingAi(() => calls++);
    final c = await pumpScreen(
      tester,
      const RecommendedJobsScreen(),
      overrides: [aiServiceProvider.overrideWithValue(CheckedAiService(ai))],
    );
    await signInSample(c);
    // The user agreed to AI earlier (the consent screen is tested elsewhere).
    await tester.runAsync(() async {
      final repo = c.read(profileRepositoryProvider);
      final uid = c.read(authRepositoryProvider).currentUser!.uid;
      final p = await repo.watchProfile(uid).first;
      await repo.saveProfile(p!.copyWith(aiConsentAt: DateTime.now()));
    });
    c.listen(currentProfileProvider, (_, _) {});
    for (var i = 0; i < 20 && !(c.read(currentProfileProvider).value?.hasAiConsent ?? false); i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(c.read(currentProfileProvider).value?.hasAiConsent, isTrue);
    await tester.pumpAndSettle();
    expect(find.textContaining('% match'), findsWidgets);
    await tester.tap(find.byKey(const Key('explain_top')));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('Why this fits you'), findsWidgets);
    expect(find.text('Sample AI'), findsWidgets);
  });
}

class _CountingAi extends FakeAiService {
  _CountingAi(this.onExplain) : super(latency: Duration.zero);

  final void Function() onExplain;

  @override
  Future<Result<List<MatchExplanation>>> explainMatches(
    Resume resume,
    List<MatchToExplain> matches,
  ) {
    onExplain();
    return super.explainMatches(resume, matches);
  }
}
