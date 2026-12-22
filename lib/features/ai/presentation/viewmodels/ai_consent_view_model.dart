import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mvvm/action_view_model.dart';
import '../../../auth/data/account_providers.dart';
import '../../data/ai_providers.dart';

/// ViewModel of the AI data consent: has the user agreed, and agreeing.
class AiConsentViewModel extends ActionViewModel {
  bool get isSample => ref.read(aiServiceProvider).isSample;

  /// True when the profile is loaded, so agreeing can be saved.
  bool get canAgree => ref.read(currentProfileProvider).value != null;

  Future<bool> hasConsent() async {
    final profile = await ref.read(currentProfileProvider.future);
    return profile?.hasAiConsent ?? false;
  }

  Future<bool> agree() {
    final profile = ref.read(currentProfileProvider).value;
    if (profile == null) return Future.value(false);
    return run(
      () => ref
          .read(profileRepositoryProvider)
          .saveProfile(profile.copyWith(aiConsentAt: DateTime.now())),
    );
  }
}

final aiConsentViewModelProvider =
    NotifierProvider.autoDispose<AiConsentViewModel, AsyncValue<void>>(AiConsentViewModel.new);

/// Rebuilds the consent screen when the profile arrives.
final aiConsentReadyProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(currentProfileProvider).value != null,
);
