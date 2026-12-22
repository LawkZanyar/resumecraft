import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/core/widgets/swipe_to_delete.dart';
import 'package:resumecraft/features/resume/data/resume_providers.dart';
import 'package:resumecraft/features/resume/presentation/views/resume_list_screen.dart';
import 'package:resumecraft/features/resume/presentation/views/resume_preview_screen.dart';
import 'package:resumecraft/shared/data/fakes/fake_resume_repository.dart';
import 'package:resumecraft/shared/data/sample/sample_employer.dart';

import '../../helpers/test_app.dart';

void main() {
  const title = 'Product Designer (Sample)';

  Future<FakeResumeRepository> pumpList(WidgetTester tester) async {
    final repo = FakeResumeRepository(latency: Duration.zero);
    final c = await pumpScreen(
      tester,
      const ResumeListScreen(),
      overrides: [resumeRepositoryProvider.overrideWithValue(repo)],
    );
    await signInSample(c);
    await tester.pumpAndSettle();
    return repo;
  }

  Future<int> count(WidgetTester tester, FakeResumeRepository repo) async =>
      (await tester.runAsync(() => repo.watchResumes(sampleSeekerId).first))!.length;

  testWidgets('swipe left deletes a resume after the Undo time', (tester) async {
    final repo = await pumpList(tester);
    final before = await count(tester, repo);
    await tester.drag(find.text(title), const Offset(-700, 0));
    await tester.pumpAndSettle();
    expect(find.text(title), findsNothing);
    expect(find.text('"$title" deleted'), findsOneWidget);
    await tester.pump(undoWindow + const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(await count(tester, repo), before - 1);
  });

  testWidgets('Undo after a swipe keeps the resume', (tester) async {
    final repo = await pumpList(tester);
    final before = await count(tester, repo);
    await tester.drag(find.text(title), const Offset(-700, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text(title), findsOneWidget);
    await tester.pump(undoWindow + const Duration(seconds: 1));
    expect(await count(tester, repo), before);
  });

  testWidgets('long-press opens the actions menu; Duplicate copies the resume', (tester) async {
    final repo = await pumpList(tester);
    final before = await count(tester, repo);
    await tester.longPress(find.text(title));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('resume_sheet_rename')), findsOneWidget);
    expect(find.byKey(const Key('resume_sheet_delete')), findsOneWidget);
    await tester.tap(find.byKey(const Key('resume_sheet_duplicate')));
    await tester.pumpAndSettle();
    expect(await count(tester, repo), before + 1);
    expect(find.text('$title (copy)'), findsOneWidget);
  });

  testWidgets('pull to refresh reloads the list', (tester) async {
    await pumpList(tester);
    await tester.fling(find.text(title), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text(title), findsOneWidget);
  });

  testWidgets('the preview can be zoomed with a pinch', (tester) async {
    final repo = FakeResumeRepository(latency: Duration.zero);
    final id = (await tester.runAsync(
      () => repo.watchResumes(sampleSeekerId).first,
    ))!.first.resumeId;
    final c = await pumpScreen(
      tester,
      ResumePreviewScreen(resumeId: id),
      overrides: [resumeRepositoryProvider.overrideWithValue(repo)],
    );
    await signInSample(c);
    await tester.pumpAndSettle();
    final zoom = find.byKey(const Key('preview_zoom'));
    expect(zoom, findsOneWidget);
    final rect = tester.getRect(zoom);
    final center = Offset(rect.center.dx, rect.top + 120); // the page is taller than the screen
    final a = await tester.startGesture(center - const Offset(40, 0), pointer: 101);
    final b = await tester.startGesture(center + const Offset(40, 0), pointer: 102);
    for (var i = 0; i < 8; i++) {
      await a.moveBy(const Offset(-15, 0));
      await b.moveBy(const Offset(15, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    final viewer = tester.widget<InteractiveViewer>(zoom);
    expect(viewer.transformationController!.value.getMaxScaleOnAxis(), greaterThan(1.2));
    expect(viewer.panEnabled, isTrue, reason: 'drag to look around while zoomed');
  });
}
