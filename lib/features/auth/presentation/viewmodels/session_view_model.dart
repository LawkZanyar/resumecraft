import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/routes.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/account_providers.dart';

/// Shared preference key: the onboarding pages were shown once.
const onboardingSeenKey = 'onboarding_seen';

/// Where the splash screen goes once the session is known, or null while
/// the account or its role is still loading.
final splashDestinationProvider = Provider<String?>((ref) {
  final auth = ref.watch(authStateProvider);
  if (auth.isLoading) return null;
  if (auth.value == null) {
    final seen = ref.watch(sharedPreferencesProvider).getBool(onboardingSeenKey) ?? false;
    return seen ? Routes.login : Routes.onboarding;
  }
  final role = ref.watch(currentRoleProvider);
  return role == null ? null : Routes.homeFor(role);
});

/// Sign-out for both roles (used by the Profile screen).
class SessionViewModel extends Notifier<void> {
  @override
  void build() {}

  Future<void> signOut() => ref.read(authRepositoryProvider).signOut();
}

final sessionViewModelProvider = NotifierProvider<SessionViewModel, void>(SessionViewModel.new);
