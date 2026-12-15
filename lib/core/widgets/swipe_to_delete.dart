import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ids of items the user just deleted with a swipe, per list ([scope]).
/// Lists hide these items at once; the real delete runs only when the Undo
/// snack bar closes without Undo.
class PendingDeletions extends Notifier<Set<String>> {
  PendingDeletions(this.scope);

  final String scope;

  @override
  Set<String> build() => const {};

  void hide(String id) => state = {...state, id};

  void show(String id) => state = {...state}..remove(id);
}

final pendingDeletionsProvider = NotifierProvider.family<PendingDeletions, Set<String>, String>(
  PendingDeletions.new,
);

/// Swipe from right to left to delete [child]. The item is hidden at once,
/// and a snack bar offers Undo for [undoWindow]; only then [delete] runs.
class SwipeToDelete extends ConsumerWidget {
  const SwipeToDelete({
    super.key,
    required this.scope,
    required this.id,
    required this.message,
    required this.delete,
    required this.child,
  });

  /// Which list the item belongs to, for example `resumes`.
  final String scope;
  final String id;

  /// Snack bar text, for example `"CV 2" deleted`.
  final String message;
  final Future<Object?> Function() delete;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey('swipe_delete_${scope}_$id'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Delete', style: TextStyle(color: scheme.onErrorContainer)),
            const SizedBox(width: 8),
            Icon(Icons.delete_outline_rounded, color: scheme.onErrorContainer),
          ],
        ),
      ),
      onDismissed: (_) =>
          deleteWithUndo(context, ref, scope: scope, id: id, message: message, delete: delete),
      child: child,
    );
  }
}

/// How long Undo is offered after a delete.
const undoWindow = Duration(seconds: 5);

/// Hides item [id] of list [scope], offers Undo, and calls [delete] when the
/// snack bar closes without Undo. Also used by long-press "Delete" menus.
Future<void> deleteWithUndo(
  BuildContext context,
  WidgetRef ref, {
  required String scope,
  required String id,
  required String message,
  required Future<Object?> Function() delete,
}) async {
  final pending = ref.read(pendingDeletionsProvider(scope).notifier);
  final messenger = ScaffoldMessenger.of(context);
  pending.hide(id);
  var undone = false;
  messenger.hideCurrentSnackBar();
  final bar = messenger.showSnackBar(
    SnackBar(
      key: const Key('undo_snackbar'),
      content: Text(message),
      duration: undoWindow,
      persist: false,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          undone = true;
          pending.show(id);
        },
      ),
    ),
  );
  await bar.closed;
  if (undone) return;
  await delete();
  pending.show(id);
}
