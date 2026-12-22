import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mvvm/action_view_model.dart';
import '../../../../shared/domain/domain.dart';
import '../../../auth/data/account_providers.dart';
import '../../data/application_providers.dart';
import 'tracker_view_model.dart';

/// The signed-in job seeker's application for a job, if any.
final myApplicationForJobProvider = Provider.autoDispose.family<JobApplication?, String>(
  (ref, jobId) => (ref.watch(applicationsProvider).value ?? const <JobApplication>[])
      .where((a) => a.jobId == jobId)
      .firstOrNull,
);

/// ViewModel of applying in the app to an employer's job post: sends a copy
/// (snapshot) of the chosen resume, so later edits do not change what the
/// employer received.
class ApplyViewModel extends ActionViewModel {
  /// Returns the new application, or null when it failed (see the state).
  Future<JobApplication?> apply(Job job, Resume resume) async {
    final uid = ref.read(currentUserIdProvider);
    final profile = ref.read(currentProfileProvider).value;
    if (uid == null || job.employerId == null) return null;
    if (!job.isOpen) {
      await run(() async => const Result<void>.err(Failure.validation('This job is closed.')));
      return null;
    }
    final repo = ref.read(applicationRepositoryProvider);
    JobApplication? saved;
    await run(() async {
      final existing = ref.read(myApplicationForJobProvider(job.jobId));
      if (existing != null && existing.isInApp) {
        return const Result<void>.err(Failure.validation('You already applied to this job.'));
      }
      // A job that was only "interested" in the tracker becomes the in-app application.
      if (existing != null) await repo.deleteApplication(existing.applicationId);
      final now = DateTime.now();
      final r = await repo.addApplication(
        JobApplication(
          applicationId: '',
          userId: uid,
          jobId: job.jobId,
          jobSnapshot: job,
          status: ApplicationStatus.applied,
          employerId: job.employerId,
          resumeId: resume.resumeId,
          resumeSnapshot: resume.toMap(),
          seekerName: profile?.fullName ?? resume.personalInformation.fullName,
          applicationDate: now,
          createdAt: now,
          updatedAt: now,
        ),
      );
      saved = r.valueOrNull;
      return r;
    });
    return saved;
  }
}

final applyViewModelProvider = NotifierProvider.autoDispose<ApplyViewModel, AsyncValue<void>>(
  ApplyViewModel.new,
);
