import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/result.dart';

/// MVVM base for screens that run one action at a time (sign in, save,
/// delete). The View watches the state to show a spinner or an error; the
/// ViewModel calls repositories and services, never widgets.
///
/// Subclasses add named methods that call [run].
abstract class ActionViewModel extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  bool get isBusy => state.isLoading;

  /// Runs [action], exposing loading and error states. Returns true on success.
  Future<bool> run(Future<Result<Object?>> Function() action) async {
    state = const AsyncLoading();
    final result = await action();
    if (!ref.mounted) return result.isOk;
    state = result.when(
      ok: (_) => const AsyncData(null),
      err: (f) => AsyncError(f, StackTrace.current),
    );
    return result.isOk;
  }

  void reset() => state = const AsyncData(null);
}
