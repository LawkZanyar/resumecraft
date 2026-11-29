import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mvvm/action_view_model.dart';
import '../../../../shared/domain/domain.dart';
import '../../data/account_providers.dart';

/// Creates the account, then the `users` document with the chosen role.
/// Routing waits (registrationInProgress) until the role is stored.
class RegisterViewModel extends ActionViewModel {
  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
  }) {
    final busy = ref.read(registrationInProgressProvider.notifier);
    final profiles = ref.read(profileRepositoryProvider);
    busy.set(true);
    return run(() async {
      try {
        final result = await ref
            .read(authRepositoryProvider)
            .register(fullName: fullName.trim(), email: email.trim(), password: password);
        final user = result.valueOrNull;
        if (user == null) return result;
        return profiles.saveProfile(
          UserProfile(
            userId: user.uid,
            role: role,
            fullName: fullName.trim(),
            email: user.email,
            createdAt: DateTime.now(),
          ),
        );
      } finally {
        busy.set(false);
      }
    });
  }
}

final registerViewModelProvider = NotifierProvider.autoDispose<RegisterViewModel, AsyncValue<void>>(
  RegisterViewModel.new,
);
