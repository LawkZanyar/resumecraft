import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../auth/data/account_providers.dart';
import '../../data/resume_providers.dart';

/// Editor key for a resume that has not been saved yet.
const newResumeKey = 'new';

enum SaveStatus { idle, saving, saved, error }

class ResumeEditorState {
  const ResumeEditorState({
    required this.draft,
    this.dirty = false,
    this.status = SaveStatus.idle,
    this.error,
  });

  final Resume draft;
  final bool dirty;
  final SaveStatus status;
  final String? error;

  bool get isNew => draft.resumeId.isEmpty;

  ResumeEditorState copyWith({Resume? draft, bool? dirty, SaveStatus? status, String? error}) =>
      ResumeEditorState(
        draft: draft ?? this.draft,
        dirty: dirty ?? this.dirty,
        status: status ?? this.status,
        error: error,
      );
}

/// Holds the resume being edited. Changes stay in memory until [save].
class ResumeEditorViewModel extends AsyncNotifier<ResumeEditorState> {
  ResumeEditorViewModel(this.resumeKey);

  final String resumeKey;

  /// Changes are saved automatically after this pause in typing.
  static Duration autosaveDelay = const Duration(seconds: 2);

  Timer? _autosave;
  bool _inFlight = false;

  @override
  Future<ResumeEditorState> build() async {
    ref.onDispose(() => _autosave?.cancel());
    if (resumeKey == newResumeKey) {
      final user = ref.read(currentUserProvider);
      final profile = ref.read(currentProfileProvider).value;
      final now = DateTime.now();
      return ResumeEditorState(
        draft: Resume(
          resumeId: '',
          userId: user?.uid ?? '',
          title: 'Untitled resume',
          createdAt: now,
          updatedAt: now,
          personalInformation: PersonalInfo(
            fullName: profile?.fullName ?? user?.displayName ?? '',
            email: user?.email ?? '',
            location: profile?.location ?? '',
          ),
        ),
      );
    }
    final result = await ref.read(resumeRepositoryProvider).getResume(resumeKey);
    return ResumeEditorState(draft: result.unwrap());
  }

  /// Applies a change to the draft.
  void edit(Resume Function(Resume draft) change) {
    final s = state.value;
    if (s == null) return;
    final next = change(s.draft);
    state = AsyncData(s.copyWith(draft: next, dirty: true, status: SaveStatus.idle));
    _autosave?.cancel();
    if (canAutosave(next)) _autosave = Timer(autosaveDelay, save);
  }

  /// A resume is saved automatically once it has a title and a name.
  static bool canAutosave(Resume r) =>
      r.title.trim().isNotEmpty && r.personalInformation.fullName.trim().length >= 2;

  Future<bool> save() async {
    _autosave?.cancel();
    final s = state.value;
    if (s == null || _inFlight) return false;
    _inFlight = true;
    state = AsyncData(s.copyWith(status: SaveStatus.saving));
    final result = await ref.read(resumeRepositoryProvider).saveResume(s.draft);
    _inFlight = false;
    if (!ref.mounted) return result.isOk;
    final current = state.value ?? s;
    state = AsyncData(
      result.when(
        ok: (saved) => current.copyWith(
          // Keep edits made while saving, but adopt the stored id.
          draft: current.draft.copyWith(resumeId: saved.resumeId, updatedAt: saved.updatedAt),
          dirty: current.draft != s.draft,
          status: SaveStatus.saved,
        ),
        err: (f) => current.copyWith(status: SaveStatus.error, error: f.message),
      ),
    );
    // Edits made during the save are saved on the next pause.
    if (result.isOk && current.draft != s.draft) _autosave = Timer(autosaveDelay, save);
    return result.isOk;
  }
}

final resumeEditorProvider = AsyncNotifierProvider.autoDispose
    .family<ResumeEditorViewModel, ResumeEditorState, String>(ResumeEditorViewModel.new);
