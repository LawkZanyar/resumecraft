import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../ai/data/ai_providers.dart';
import '../../../ai/domain/ai_models.dart';
import '../../../applications/data/application_providers.dart';
import '../../../applications/presentation/viewmodels/tracker_view_model.dart';
import '../../../auth/data/account_providers.dart';

class CompatibilityState {
  const CompatibilityState({this.resume, this.result, this.saving = false});

  final Resume? resume;
  final AsyncValue<CompatibilityResult>? result;
  final bool saving;
}

/// ViewModel of the job compatibility check: one resume against one job,
/// and saving the match score in the tracker.
class CompatibilityViewModel extends Notifier<CompatibilityState> {
  @override
  CompatibilityState build() => const CompatibilityState();

  void select(Resume? r) => state = CompatibilityState(resume: r);

  Future<void> check(Job job) async {
    final r = state.resume;
    if (r == null) return;
    state = CompatibilityState(resume: r, result: const AsyncLoading());
    final out = await ref.read(aiServiceProvider).analyzeCompatibility(r, job);
    if (!ref.mounted) return;
    state = CompatibilityState(
      resume: r,
      result: out.when(ok: AsyncData.new, err: (f) => AsyncError(f, StackTrace.current)),
    );
  }

  /// Stores the score on the tracked application (adding the job if needed).
  Future<Result<Object?>> saveToTracker(Job job, CompatibilityResult c) async {
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return const Result.err(Failure.auth('Not signed in.'));
    state = CompatibilityState(resume: state.resume, result: state.result, saving: true);
    final repo = ref.read(applicationRepositoryProvider);
    final existing = (ref.read(applicationsProvider).value ?? const <JobApplication>[])
        .where((a) => a.jobId == job.jobId)
        .firstOrNull;
    final Result<Object?> r = existing != null
        ? await repo.updateApplication(existing.copyWith(matchScore: c.score))
        : await repo.addApplication(
            JobApplication(
              applicationId: '',
              userId: uid,
              jobId: job.jobId,
              jobSnapshot: job,
              status: ApplicationStatus.interested,
              matchScore: c.score,
              createdAt: DateTime.now(),
            ),
          );
    if (ref.mounted) {
      state = CompatibilityState(resume: state.resume, result: state.result);
    }
    return r;
  }
}

final compatibilityViewModelProvider =
    NotifierProvider.autoDispose<CompatibilityViewModel, CompatibilityState>(
      CompatibilityViewModel.new,
    );
