import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../auth/presentation/viewmodels/session_view_model.dart';

/// ViewModel of the first-launch pages: remembers that they were shown.
class OnboardingViewModel extends Notifier<void> {
  @override
  void build() {}

  Future<void> markSeen() => ref.read(sharedPreferencesProvider).setBool(onboardingSeenKey, true);
}

final onboardingViewModelProvider = NotifierProvider<OnboardingViewModel, void>(
  OnboardingViewModel.new,
);
