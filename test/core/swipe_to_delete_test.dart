import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/core/widgets/swipe_to_delete.dart';

/// A tiny list that hides pending deletions, like the real lists do.
class _List extends ConsumerWidget {
  const _List(this.deleted);

  final List<String> deleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(pendingDeletionsProvider('test'));
    return Scaffold(
      body: ListView(
        children: [
          for (final id in ['a', 'b'])
            if (!hidden.contains(id) && !deleted.contains(id))
              SwipeToDelete(
                scope: 'test',
                id: id,
                message: '$id deleted',
                delete: () async => deleted.add(id),
                child: ListTile(title: Text('Item $id')),
              ),
        ],
      ),
    );
  }
}

void main() {
  Future<List<String>> pump(WidgetTester tester) async {
    final deleted = <String>[];
    await tester.pumpWidget(ProviderScope(child: MaterialApp(home: _List(deleted))));
    return deleted;
  }

  testWidgets('swiping hides the item and deletes it after the Undo time', (tester) async {
    final deleted = await pump(tester);
    await tester.drag(find.text('Item a'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Item a'), findsNothing);
    expect(find.text('a deleted'), findsOneWidget);
    expect(deleted, isEmpty, reason: 'nothing is deleted while Undo is offered');
    await tester.pump(undoWindow + const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(deleted, ['a']);
  });

  testWidgets('Undo brings the item back and nothing is deleted', (tester) async {
    final deleted = await pump(tester);
    await tester.drag(find.text('Item b'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Item b'), findsOneWidget);
    await tester.pump(undoWindow + const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(deleted, isEmpty);
  });

  testWidgets('swiping the other way does nothing', (tester) async {
    final deleted = await pump(tester);
    await tester.drag(find.text('Item a'), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Item a'), findsOneWidget);
    expect(deleted, isEmpty);
  });
}
