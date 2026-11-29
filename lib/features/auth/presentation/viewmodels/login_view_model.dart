import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mvvm/action_view_model.dart';
import '../../data/account_providers.dart';

/// Sign-in form. After success the router opens the role's first screen.
class LoginViewModel extends ActionViewModel {
  Future<bool> signIn({required String email, required String password}) =>
      run(() => ref.read(authRepositoryProvider).signIn(email: email.trim(), password: password));
}

final loginViewModelProvider = NotifierProvider.autoDispose<LoginViewModel, AsyncValue<void>>(
  LoginViewModel.new,
);
