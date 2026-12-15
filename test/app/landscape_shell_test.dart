import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/router.dart';
import 'package:resumecraft/app/routes.dart';

import '../helpers/landscape.dart';

void main() {
  testWidgets('portrait: the tabs are a bottom bar', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpSignedInApp(tester);
    expect(find.byKey(const Key('shell_bottom_bar')), findsOneWidget);
    expect(find.byKey(const Key('shell_rail')), findsNothing);
  });

  testWidgets('landscape: the tabs move to a side rail and still switch tabs', (tester) async {
    setLandscapePhone(tester);
    final c = await pumpSignedInApp(tester);
    expect(find.byKey(const Key('shell_rail')), findsOneWidget);
    expect(find.byKey(const Key('shell_bottom_bar')), findsNothing);
    await tester.tap(find.text('Jobs'));
    await tester.pumpAndSettle();
    expect(c.read(routerProvider).state.uri.path, Routes.jobs);
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape employer: the rail shows the employer tabs', (tester) async {
    setLandscapePhone(tester);
    await pumpSignedInApp(tester, employer: true);
    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Applicants'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape Messages: the chat opens next to the list', (tester) async {
    setLandscapePhone(tester);
    final c = await pumpSignedInApp(tester, employer: true);
    await expectFitsAt(tester, c, Routes.messages);
    // The first conversation is already open in the right pane.
    expect(find.byKey(const Key('chat_input')), findsOneWidget);
    expect(c.read(routerProvider).state.uri.path, Routes.messages);
  });

  for (final r in [
    Routes.inbox,
    Routes.chat('nova-02_sample-user'),
    Routes.deleteAccount,
    Routes.vault,
  ]) {
    testWidgets('landscape fits: $r', (tester) async {
      setLandscapePhone(tester);
      final c = await pumpSignedInApp(tester);
      await expectFitsAt(tester, c, r);
    });
  }
}
