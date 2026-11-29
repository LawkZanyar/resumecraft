import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mvvm/action_view_model.dart';
import '../../data/account_providers.dart';

/// Sends a password reset email. The answer never reveals whether the
/// account exists.
class ResetPasswordViewModel extends ActionViewModel {
  Future<bool> sendReset(String email) =>
      run(() => ref.read(authRepositoryProvider).sendPasswordReset(email.trim()));
}

final resetPasswordViewModelProvider =
    NotifierProvider.autoDispose<ResetPasswordViewModel, AsyncValue<void>>(
      ResetPasswordViewModel.new,
    );
