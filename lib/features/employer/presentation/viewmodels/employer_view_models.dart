import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../../core/widgets/swipe_to_delete.dart';
import '../../../../shared/domain/domain.dart';
import '../../../applications/data/application_providers.dart';
import '../../../auth/data/account_providers.dart';
import '../../../jobs/data/jobs_providers.dart';

/// The signed-in employer's job posts (open and closed), newest first.
///
/// The employer providers here are autoDispose: they end when no screen
/// uses them, so after signing out and in again they start fresh instead of
/// updating old ones while the dashboard builds (Flutter does not allow that).
final employerPostsProvider = StreamProvider.autoDispose<List<Job>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(jobPostRepositoryProvider).watchEmployerPosts(uid);
});

/// In-app applications to the signed-in employer's posts, newest first.
final employerApplicationsProvider = StreamProvider.autoDispose<List<JobApplication>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(applicationRepositoryProvider).watchEmployerApplications(uid);
});

/// Numbers for the employer dashboard.
class EmployerDashboard {
  const EmployerDashboard({
    required this.companyName,
    required this.openJobs,
    required this.closedJobs,
    required this.applicants,
    required this.newApplicants,
    required this.byStatus,
    required this.recent,
  });

  final String companyName;
  final int openJobs;
  final int closedJobs;
  final int applicants;

  /// Applications still waiting for a first answer, from the last 7 days.
  final int newApplicants;
  final Map<ApplicationStatus, int> byStatus;
  final List<JobApplication> recent;

  static EmployerDashboard from({
    required String companyName,
    required List<Job> posts,
    required List<JobApplication> apps,
    required DateTime now,
  }) {
    final week = now.subtract(const Duration(days: 7));
    final by = <ApplicationStatus, int>{for (final s in ApplicationStatus.employerChoices) s: 0};
    for (final a in apps) {
      by[a.status] = (by[a.status] ?? 0) + 1;
    }
    return EmployerDashboard(
      companyName: companyName,
      openJobs: posts.where((j) => j.isOpen).length,
      closedJobs: posts.where((j) => !j.isOpen).length,
      applicants: apps.length,
      newApplicants: apps
          .where((a) => a.status == ApplicationStatus.applied && a.createdAt.isAfter(week))
          .length,
      byStatus: by,
      recent: apps.take(3).toList(),
    );
  }
}

/// ViewModel of the employer dashboard: combines the employer's posts and
/// applicants into the tailored summary.
class EmployerDashboardViewModel extends Notifier<AsyncValue<EmployerDashboard>> {
  @override
  AsyncValue<EmployerDashboard> build() {
    final posts = ref.watch(employerPostsProvider);
    final apps = ref.watch(employerApplicationsProvider);
    final company = ref.watch(currentProfileProvider).value?.displayCompany ?? '';
    final now = ref.watch(clockProvider)();
    if (posts.hasError) return AsyncError(posts.error!, posts.stackTrace!);
    if (apps.hasError) return AsyncError(apps.error!, apps.stackTrace!);
    if (!posts.hasValue || !apps.hasValue) return const AsyncLoading();
    return AsyncData(
      EmployerDashboard.from(
        companyName: company,
        posts: posts.requireValue,
        apps: apps.requireValue,
        now: now,
      ),
    );
  }

  void refresh() {
    ref.invalidate(employerPostsProvider);
    ref.invalidate(employerApplicationsProvider);
  }
}

final employerDashboardViewModelProvider =
    NotifierProvider.autoDispose<EmployerDashboardViewModel, AsyncValue<EmployerDashboard>>(
      EmployerDashboardViewModel.new,
    );

/// ViewModel of "My Jobs": the employer's posts with applicant counts.
class MyJobsViewModel extends Notifier<AsyncValue<List<(Job, int)>>> {
  /// Pending-deletion scope of My Jobs (see [SwipeToDelete]).
  static const scope = 'my-jobs';

  @override
  AsyncValue<List<(Job, int)>> build() {
    final posts = ref.watch(employerPostsProvider);
    final apps = ref.watch(employerApplicationsProvider).value ?? const <JobApplication>[];
    final hidden = ref.watch(pendingDeletionsProvider(scope));
    return posts.whenData(
      (list) => [
        for (final j in list)
          if (!hidden.contains(j.jobId)) (j, apps.where((a) => a.jobId == j.jobId).length),
      ],
    );
  }

  Future<void> refresh() async {
    ref.invalidate(employerPostsProvider);
    await ref.read(employerPostsProvider.future);
  }

  Future<Result<void>> setOpen(Job job, bool open) => ref
      .read(jobPostRepositoryProvider)
      .setStatus(job.jobId, open ? JobStatus.open : JobStatus.closed);

  Future<Result<void>> delete(String jobId) =>
      ref.read(jobPostRepositoryProvider).deletePost(jobId);
}

final myJobsViewModelProvider =
    NotifierProvider.autoDispose<MyJobsViewModel, AsyncValue<List<(Job, int)>>>(
      MyJobsViewModel.new,
    );

/// Filter of the applicants list: all jobs or one job.
class ApplicantsFilter extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? jobId) => state = jobId;
}

final applicantsFilterProvider = NotifierProvider<ApplicantsFilter, String?>(ApplicantsFilter.new);

/// ViewModel of the Applicants tab: applications, optionally for one job.
class ApplicantsViewModel extends Notifier<AsyncValue<List<JobApplication>>> {
  @override
  AsyncValue<List<JobApplication>> build() {
    final jobId = ref.watch(applicantsFilterProvider);
    return ref
        .watch(employerApplicationsProvider)
        .whenData((l) => jobId == null ? l : l.where((a) => a.jobId == jobId).toList());
  }

  void refresh() => ref.invalidate(employerApplicationsProvider);
}

final applicantsViewModelProvider =
    NotifierProvider.autoDispose<ApplicantsViewModel, AsyncValue<List<JobApplication>>>(
      ApplicantsViewModel.new,
    );
