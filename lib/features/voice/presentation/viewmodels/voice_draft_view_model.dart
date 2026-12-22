import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../ai/data/ai_providers.dart';
import '../../../ai/domain/ai_models.dart';
import '../../../auth/data/account_providers.dart';
import '../../../resume/data/resume_providers.dart';
import '../../domain/voice_merge.dart';

/// ViewModel of voice to resume: the organized draft waiting for review,
/// organizing a transcript with AI, and adding the reviewed draft to a
/// resume.
class VoiceDraftViewModel extends Notifier<VoiceResumeDraft?> {
  @override
  VoiceResumeDraft? build() => null;

  void set(VoiceResumeDraft? draft) => state = draft;

  void update(VoiceResumeDraft Function(VoiceResumeDraft d) change) {
    final d = state;
    if (d != null) state = change(d);
  }

  /// Organizes the spoken (or typed) [transcript] into resume sections and
  /// keeps the result as the draft. Returns the failure, or null.
  Future<Failure?> organize(String transcript) async {
    final r = await ref.read(aiServiceProvider).structureVoiceTranscript(transcript);
    return r.when(
      ok: (draft) {
        state = draft;
        return null;
      },
      err: (f) => f,
    );
  }

  /// Adds the draft to [target], or to a new resume, and clears the draft.
  Future<Result<Resume>> addTo(Resume? target) async {
    final draft = state;
    if (draft == null) return const Result.err(Failure(FailureKind.validation, 'Nothing to add.'));
    final now = DateTime.now();
    final base =
        target ??
        Resume(
          resumeId: '',
          userId: ref.read(currentUserIdProvider) ?? '',
          title: 'Voice resume',
          createdAt: now,
          updatedAt: now,
        );
    final r = await ref.read(resumeRepositoryProvider).saveResume(mergeVoiceDraft(base, draft));
    if (r.isOk) state = null;
    return r;
  }
}

final voiceDraftProvider = NotifierProvider<VoiceDraftViewModel, VoiceResumeDraft?>(
  VoiceDraftViewModel.new,
);
