import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../applications/data/application_providers.dart';
import '../../../applications/presentation/viewmodels/tracker_view_model.dart';
import '../../../auth/data/account_providers.dart';
import '../../data/jobs_providers.dart';

/// A job by id: an employer's in-app post, a sample or Jooble listing, or a
/// listing from an earlier session found in saved jobs or tracker snapshots.
final jobByIdProvider = FutureProvider.autoDispose.family<Job, String>((ref, id) async {
  final post = await ref.watch(jobPostByIdProvider(id).future);
  if (post != null) return post;
  final r = await ref.watch(jobRepositoryProvider).getJob(id);
  if (r.isOk) return r.unwrap();
  final saved = await ref.watch(savedJobsProvider.future);
  final fromSaved = saved.where((j) => j.jobId == id).firstOrNull;
  if (fromSaved != null) return fromSaved;
  final apps = await ref.watch(applicationsProvider.future);
  final fromApps = apps.where((a) => a.jobId == id).firstOrNull?.jobSnapshot;
  if (fromApps != null) return fromApps;
  return r.unwrap();
});

/// An employer's in-app post by id, live (null for other listings).
final jobPostByIdProvider = StreamProvider.family<Job?, String>(
  (ref, id) => ref.watch(jobPostRepositoryProvider).watchPost(id),
);

final savedJobsProvider = StreamProvider.autoDispose<List<Job>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(jobRepositoryProvider).watchSavedJobs(uid);
});

final isJobSavedProvider = Provider.autoDispose.family<bool, String>(
  (ref, id) => ref.watch(savedJobsProvider).value?.any((j) => j.jobId == id) ?? false,
);

/// ViewModel of the job details screen: save/unsave and track a job.
class JobDetailsViewModel extends Notifier<void> {
  @override
  void build() {}

  Future<Result<void>> toggleSave(Job job) async {
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return const Result.err(Failure.auth('Not signed in.'));
    final repo = ref.read(jobRepositoryProvider);
    return ref.read(isJobSavedProvider(job.jobId))
        ? repo.removeSavedJob(uid, job.jobId)
        : repo.saveJob(uid, job);
  }

  /// Adds the job to the tracker as "Interested".
  Future<Result<JobApplication>> track(Job job) async {
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return const Result.err(Failure.auth('Not signed in.'));
    return ref
        .read(applicationRepositoryProvider)
        .addApplication(
          JobApplication(
            applicationId: '',
            userId: uid,
            jobId: job.jobId,
            jobSnapshot: job,
            status: ApplicationStatus.interested,
            createdAt: DateTime.now(),
          ),
        );
  }
}

final jobDetailsViewModelProvider = NotifierProvider<JobDetailsViewModel, void>(
  JobDetailsViewModel.new,
);
