import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/core/permissions/permission_service.dart';
import 'package:resumecraft/features/ai/data/checked_ai_service.dart';
import 'package:resumecraft/features/ai/data/fake_ai_service.dart';
import 'package:resumecraft/features/ai/data/resume_text_parser.dart';
import 'package:resumecraft/features/voice/data/speech_service.dart';
import 'package:resumecraft/features/voice/data/voice_providers.dart';
import 'package:resumecraft/features/voice/presentation/widgets/voice_input_button.dart';
import 'package:resumecraft/shared/data/sample/sample_resumes.dart';

import '../../helpers/test_app.dart';

/// Made-up OCR output of a photographed resume.
const ocrText = '''
LANA AZIZ
Marketing Coordinator
lana.aziz@example.com  +964 750 111 2222
Erbil, Iraq

PROFILE
Marketing coordinator who plans social media content for small shops.

EXPERIENCE
Marketing Assistant at Cedar & Pine Marketing
2022 - Present
- planned weekly posts for five clients
- wrote product descriptions
Sales Intern, Atlas Telecom
2021 - 2022
- helped customers choose phone plans

EDUCATION
BA Business Administration, Example University
2017 - 2021

SKILLS
Canva, Copywriting, Customer service | Microsoft Excel

LANGUAGES
Kurdish (Native), English (Fluent)
''';

class FakeSpeech implements SpeechService {
  FakeSpeech(this.phrases, {this.available = true});
  final List<String> phrases;
  final bool available;

  @override
  Future<bool> initialize() async => available;

  @override
  Future<void> start(void Function(SpeechEvent event) onEvent) async {
    for (final p in phrases) {
      onEvent(SpeechWords(p, isFinal: false));
      onEvent(SpeechWords(p, isFinal: true));
    }
    onEvent(const SpeechDone());
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}
}

class GrantedPermissions implements PermissionService {
  @override
  Future<PermissionStatus> status(AppPermission p) async => PermissionStatus.granted;
  @override
  Future<PermissionStatus> request(AppPermission p) async => PermissionStatus.granted;
  @override
  Future<bool> openSettings() async => true;
}

void main() {
  group('ResumeTextParser', () {
    final p = ResumeTextParser(ocrText).parse();

    test('finds contact details and summary', () {
      expect(p.personal.fullName, 'Lana Aziz');
      expect(p.personal.jobTitle, 'Marketing Coordinator');
      expect(p.personal.email, 'lana.aziz@example.com');
      expect(p.personal.phone, contains('750'));
      expect(p.personal.summary, contains('social media'));
    });

    test('splits experience entries with dates and bullets', () {
      expect(p.experience, hasLength(2));
      final first = p.experience.first;
      expect(first.role, 'Marketing Assistant');
      expect(first.company, 'Cedar & Pine Marketing');
      expect(first.startDate, '2022');
      expect(first.isCurrent, isTrue);
      expect(first.description, contains('weekly posts'));
      expect(p.experience[1].company, 'Atlas Telecom');
      expect(p.uncertainFields, contains('experience.0.role'));
    });

    test('reads education, skills and languages', () {
      expect(p.education.single.institution, 'Example University');
      expect(p.education.single.degree, contains('BA'));
      expect(
        p.skills,
        containsAll(['Canva', 'Copywriting', 'Customer service', 'Microsoft Excel']),
      );
      expect(p.languages.map((l) => l.name), ['Kurdish', 'English']);
      expect(p.languages.first.level, 'Native');
    });

    test('keeps description lines when OCR drops the bullet symbols', () {
      final noBullets = ocrText.replaceAll(RegExp(r'^- ', multiLine: true), '');
      final q = ResumeTextParser(noBullets).parse();
      expect(q.experience.first.description, contains('weekly posts'));
      expect(q.experience.first.description, contains('product descriptions'));
      expect(q.experience.first.company, 'Cedar & Pine Marketing');
    });

    test('nothing in the result is invented', () {
      final text = ocrText.toLowerCase();
      for (final e in p.experience) {
        expect(text, contains(e.role.toLowerCase()));
        expect(text, contains(e.company.toLowerCase()));
      }
    });
  });

  group('AI service: scan and rewrite', () {
    final ai = CheckedAiService(FakeAiService(latency: Duration.zero));

    test('empty scan text is reported clearly', () async {
      final r = await ai.parseResumeText('   ');
      expect(r.isOk, isFalse);
    });

    test('rewritten resume keeps facts and improves wording', () async {
      final resume = sampleResumes(
        'u',
        DateTime(2026),
      ).last; // "worked on the app and helped the team"
      final out = (await ai.rewriteResume(resume)).unwrap();
      expect(out.experience.first.description, startsWith('Contributed to'));
      expect(out.experience.first.company, resume.experience.first.company);
      expect(out.education.first.degree, resume.education.first.degree);
    });
  });

  group('speech', () {
    testWidgets('mic button appends recognized phrases to the editable text', (tester) async {
      final text = TextEditingController(text: 'I studied business');
      await pumpScreen(
        tester,
        Scaffold(
          body: Column(children: [VoiceInputButton(controller: text, large: true)]),
        ),
        overrides: [
          speechServiceProvider.overrideWithValue(FakeSpeech(['i worked at a shop'])),
          permissionServiceProvider.overrideWithValue(GrantedPermissions()),
        ],
      );
      await tester.tap(find.byKey(const Key('mic_button')));
      await tester.pumpAndSettle();
      expect(text.text, 'I studied business. I worked at a shop');
    });

    testWidgets('devices without speech recognition explain the typing fallback', (tester) async {
      final text = TextEditingController();
      await pumpScreen(
        tester,
        Scaffold(
          body: Column(children: [VoiceInputButton(controller: text)]),
        ),
        overrides: [
          speechServiceProvider.overrideWithValue(FakeSpeech(const [], available: false)),
          permissionServiceProvider.overrideWithValue(GrantedPermissions()),
        ],
      );
      await tester.tap(find.byKey(const Key('mic_button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('You can type instead'), findsOneWidget);
    });
  });
}
