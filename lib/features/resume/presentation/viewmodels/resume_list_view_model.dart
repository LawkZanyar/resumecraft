import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../auth/data/account_providers.dart';
import '../../data/resume_providers.dart';
import '../../domain/resume_completion.dart';

/// The signed-in user's resumes, most recently updated first.
final userResumesProvider = StreamProvider<List<Resume>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(resumeRepositoryProvider).watchResumes(uid);
});

/// One resume from the live list, or null when it does not exist.
final resumeByIdProvider = Provider.family<AsyncValue<Resume?>, String>(
  (ref, id) => ref
      .watch(userResumesProvider)
      .whenData((list) => list.where((r) => r.resumeId == id).firstOrNull),
);

/// The most recently edited resume, shown on Home.
final latestResumeProvider = Provider<AsyncValue<Resume?>>(
  (ref) => ref.watch(userResumesProvider).whenData((l) => l.firstOrNull),
);

/// Completion of the most recently edited resume (rule-based, not AI).
final latestCompletionProvider = Provider<AsyncValue<ResumeCompletion?>>(
  (ref) => ref.watch(latestResumeProvider).whenData((r) => r == null ? null : ResumeCompletion(r)),
);

/// ViewModel of My Resumes: the live list and the actions on one resume.
class ResumeListViewModel extends Notifier<AsyncValue<List<Resume>>> {
  @override
  AsyncValue<List<Resume>> build() => ref.watch(userResumesProvider);

  ResumeRepository get _repo => ref.read(resumeRepositoryProvider);

  Future<Result<void>> rename(String resumeId, String title) => _repo.renameResume(resumeId, title);

  Future<Result<Resume>> duplicate(String resumeId) => _repo.duplicateResume(resumeId);

  Future<Result<void>> delete(String resumeId) => _repo.deleteResume(resumeId);

  /// Saves a changed resume (template, customization, AI changes).
  Future<Result<Resume>> save(Resume resume) => _repo.saveResume(resume);
}

final resumeListViewModelProvider = NotifierProvider<ResumeListViewModel, AsyncValue<List<Resume>>>(
  ResumeListViewModel.new,
);
