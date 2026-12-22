import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:resumecraft/features/ai/data/ai_providers.dart';
import 'package:resumecraft/features/ai/data/checked_ai_service.dart';
import 'package:resumecraft/features/ai/data/fake_ai_service.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/resume/data/resume_providers.dart';
import 'package:resumecraft/features/scanner/data/ocr_service.dart';
import 'package:resumecraft/features/scanner/data/scanner_providers.dart';
import 'package:resumecraft/features/scanner/domain/scan_merge.dart';
import 'package:resumecraft/features/scanner/presentation/viewmodels/scan_view_model.dart';
import 'package:resumecraft/features/scanner/presentation/views/scan_review_screen.dart';
import 'package:resumecraft/shared/data/fakes/fake_resume_repository.dart';
import 'package:resumecraft/shared/data/sample/sample_resumes.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';
import '../ai/scan_voice_test.dart' show ocrText;

class FakeOcr implements OcrService {
  FakeOcr(this.text);
  final String text;

  @override
  Future<Result<OcrResult>> recognize(List<String> imagePaths) async =>
      Result.ok(OcrResult(pages: [for (final _ in imagePaths) text]));
}

Future<ProviderContainer> scanContainer(String text) async {
  final base = await baseOverrides();
  final c = ProviderContainer(
    overrides: [
      ...base,
      ocrServiceProvider.overrideWithValue(FakeOcr(text)),
      aiServiceProvider.overrideWithValue(CheckedAiService(FakeAiService(latency: Duration.zero))),
      resumeRepositoryProvider.overrideWithValue(FakeResumeRepository(latency: Duration.zero)),
    ],
  );
  addTearDown(c.dispose);
  await signInSample(c);
  return c;
}

void main() {
  group('ScanController', () {
    test('empty OCR result explains how to retake', () async {
      final c = await scanContainer('');
      c.read(scanControllerProvider.notifier).addPages(['/p1.jpg']);
      expect(await c.read(scanControllerProvider.notifier).read(), isFalse);
      expect(c.read(scanControllerProvider).message, contains('No text was found'));
    });

    test('poor OCR result stops with advice, and can continue anyway', () async {
      final c = await scanContainer('Lana Aziz lana@example.com');
      final ctrl = c.read(scanControllerProvider.notifier)..addPages(['/p1.jpg']);
      expect(await ctrl.read(), isFalse);
      expect(c.read(scanControllerProvider).message, contains('could be read'));
      expect(await ctrl.read(anyway: true), isTrue);
    });

    test('a good scan of two pages is parsed for review', () async {
      final c = await scanContainer(ocrText);
      final ctrl = c.read(scanControllerProvider.notifier)
        ..addPages(['/p1.jpg', '/p2.jpg'])
        ..removePage(1);
      expect(c.read(scanControllerProvider).pages, ['/p1.jpg']);
      expect(await ctrl.read(), isTrue);
      final parsed = c.read(scanControllerProvider).parsed!;
      expect(parsed.personal.fullName, 'Lana Aziz');
      expect(parsed.uncertainFields, isNotEmpty);
    });
  });

  test('merge keeps existing content and adds only new entries', () {
    final target = sampleResumes('u', DateTime(2026)).first;
    final scanned = target.copyWith(
      personalInformation: const PersonalInfo(fullName: 'Other Name', phone: '123'),
      experience: [
        target.experience.first,
        const Experience(id: 'x', company: 'New Co', role: 'Helper'),
      ],
      skills: const ['figma', 'Canva'],
    );
    final merged = mergeScanned(target, scanned);
    expect(merged.personalInformation.fullName, 'Sara Ahmed');
    expect(merged.experience.length, target.experience.length + 1);
    expect(merged.skills.where((s) => s.toLowerCase() == 'figma'), hasLength(1));
    expect(merged.skills, contains('Canva'));
  });

  testWidgets('review highlights uncertain fields and creates a resume', (tester) async {
    final c = await scanContainer(ocrText);
    c.read(scanControllerProvider.notifier).addPages(['/p1.jpg']);
    await c.read(scanControllerProvider.notifier).read();
    // Consent is not needed here: the review only uses the parsed result.
    await c
        .read(profileRepositoryProvider)
        .saveProfile(
          UserProfile(
            userId: 'sample-user',
            fullName: 'Sara',
            email: 's@example.com',
            createdAt: DateTime(2026),
          ),
        );
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const ScanReviewScreen()),
        GoRoute(path: '/resumes/:id/edit', builder: (_, _) => const Text('editor')),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('fields are highlighted'), findsOneWidget);
    expect(find.text('Please check: the scan was unsure about this'), findsWidgets);
    await tester.scrollUntilVisible(
      find.byKey(const Key('scan_save')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('scan_save')));
    await tester.pumpAndSettle();
    expect(find.text('editor'), findsOneWidget);
  });
}
