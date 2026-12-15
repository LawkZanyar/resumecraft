import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/features/resume/data/firestore_resume_repository.dart';
import 'package:resumecraft/features/resume/data/resume_pdf_builder.dart';
import 'package:resumecraft/features/resume/domain/resume_completion.dart';
import 'package:resumecraft/features/resume/presentation/views/pdf_export_screen.dart';
import 'package:resumecraft/shared/data/sample/sample_resumes.dart';
import 'package:resumecraft/shared/domain/domain.dart';

Resume _empty(String userId) => Resume(
  resumeId: '',
  userId: userId,
  title: 'Mine',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  final sample = sampleResumes('u1', DateTime(2026, 11, 15)).first;

  group('ResumeCompletion', () {
    test('empty resume is 0% and lists what is missing', () {
      final c = ResumeCompletion(_empty('u'));
      expect(c.percent, 0);
      expect(c.missing, contains('Full name'));
    });
    test('the full sample resume is complete', () {
      expect(ResumeCompletion(sample).percent, 100);
      expect(ResumeCompletion(sample).missing, isEmpty);
    });
    test('partial resume is in between', () {
      final r = _empty('u').copyWith(
        personalInformation: const PersonalInfo(fullName: 'Sara', email: 's@example.com'),
        skills: const ['A', 'B', 'C'],
      );
      expect(ResumeCompletion(r).percent, 30);
    });
  });

  group('FirestoreResumeRepository', () {
    test('create, list per user, rename, duplicate, delete', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreResumeRepository(db);
      final created = (await repo.saveResume(_empty('u1'))).unwrap();
      expect(created.resumeId, isNotEmpty);
      await repo.saveResume(_empty('u2'));

      expect(await repo.watchResumes('u1').first, hasLength(1));
      await repo.renameResume(created.resumeId, 'Renamed');
      expect((await repo.getResume(created.resumeId)).unwrap().title, 'Renamed');

      final copy = (await repo.duplicateResume(created.resumeId)).unwrap();
      expect(copy.resumeId, isNot(created.resumeId));
      expect(await repo.watchResumes('u1').first, hasLength(2));

      await repo.deleteResume(created.resumeId);
      expect((await repo.getResume(created.resumeId)).failureOrNull?.kind, FailureKind.notFound);

      await repo.deleteAllForUser('u1');
      expect(await repo.watchResumes('u1').first, isEmpty);
      expect(await repo.watchResumes('u2').first, hasLength(1));
    });

    test('a saved resume survives a round trip', () async {
      final repo = FirestoreResumeRepository(FakeFirebaseFirestore());
      final saved = (await repo.saveResume(sample.copyWith(resumeId: ''))).unwrap();
      final back = (await repo.getResume(saved.resumeId)).unwrap();
      expect(back.experience.first.company, 'Northwind Studio');
      expect(back.customization.font, sample.customization.font);
    });
  });

  group('PDF export', () {
    for (final template in ['classic', 'modern', 'minimal']) {
      for (final layout in ResumeLayout.values) {
        for (final font in ResumeFont.values) {
          test('$template / ${layout.name} / ${font.name} builds a valid PDF', () async {
            final r = sample.copyWith(
              templateId: template,
              customization: sample.customization.copyWith(layout: layout, font: font),
            );
            final bytes = await ResumePdfBuilder(r).build();
            expect(bytes.length, greaterThan(1000));
            expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
          });
        }
      }
    }

    test('unsupported characters are replaced, not crashing the build', () async {
      expect(ResumePdfBuilder.clean('A – B • “C” …'), 'A - B - "C" ...');
      final r = sample.copyWith(
        personalInformation: sample.personalInformation.copyWith(fullName: 'Sara 😀 Ahmed'),
      );
      expect((await ResumePdfBuilder(r).build()).length, greaterThan(1000));
    });

    test('file names are safe', () {
      expect(pdfFileName(sample), 'Product_Designer_Sample.pdf');
    });
  });
}
