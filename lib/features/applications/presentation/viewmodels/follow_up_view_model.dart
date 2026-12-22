import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../ai/data/ai_providers.dart';
import '../../../ai/domain/ai_models.dart';
import '../../../auth/data/account_providers.dart';

/// ViewModel of the follow-up message sheet: asks the AI for a short,
/// polite follow-up about one tracked application (again on [generate]).
class FollowUpMessageViewModel extends Notifier<AsyncValue<TextSuggestion>> {
  FollowUpMessageViewModel(this.application);

  final JobApplication application;

  @override
  AsyncValue<TextSuggestion> build() {
    Future.microtask(generate);
    return const AsyncLoading();
  }

  Future<void> generate() async {
    state = const AsyncLoading();
    final name = ref.read(currentProfileProvider).value?.fullName ?? '';
    final r = await ref
        .read(aiServiceProvider)
        .generateFollowUpMessage(application: application, userName: name);
    if (!ref.mounted) return;
    state = r.when(ok: AsyncData.new, err: (f) => AsyncError(f, StackTrace.current));
  }
}

final followUpMessageViewModelProvider = NotifierProvider.autoDispose
    .family<FollowUpMessageViewModel, AsyncValue<TextSuggestion>, JobApplication>(
      FollowUpMessageViewModel.new,
    );
