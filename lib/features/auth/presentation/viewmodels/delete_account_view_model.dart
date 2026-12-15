import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mvvm/action_view_model.dart';
import '../../data/account_deletion_providers.dart';

/// Deletes the account and every piece of the user's data after the
/// password is confirmed again.
class DeleteAccountViewModel extends ActionViewModel {
  Future<bool> deleteEverything(String password) =>
      run(() => ref.read(accountDeletionProvider).deleteEverything(password));
}

final deleteAccountViewModelProvider =
    NotifierProvider.autoDispose<DeleteAccountViewModel, AsyncValue<void>>(
      DeleteAccountViewModel.new,
    );
