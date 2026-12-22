import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mvvm/action_view_model.dart';
import '../../../../shared/domain/domain.dart';
import '../../../applications/data/application_providers.dart';
import '../../../auth/data/account_providers.dart';
import '../../../jobs/data/jobs_providers.dart';
import '../../../push/data/push_providers.dart';
import 'employer_view_models.dart';

/// Job types offered in the post form.
const jobTypes = ['Full-time', 'Part-time', 'Internship', 'Contract', 'Remote'];

/// What the employer typed into the job post form.
class JobPostInput {
  const JobPostInput({
    required this.title,
    required this.location,
    required this.employmentType,
    required this.description,
    required this.requiredSkills,
    this.niceToHave = const [],
    this.salaryMin,
    this.salaryMax,
    this.latitude,
    this.longitude,
  });

  final String title;
  final String location;
  final String employmentType;
  final String description;
  final List<String> requiredSkills;
  final List<String> niceToHave;
  final int? salaryMin;
  final int? salaryMax;
  final double? latitude;
  final double? longitude;

  /// A message for the first problem, or null when the post can be saved.
  String? validate() {
    if (title.trim().length < 3) return 'Enter a job title.';
    if (location.trim().isEmpty) return 'Enter the city.';
    if (description.trim().length < 20) return 'Describe the job in at least 20 characters.';
    if (requiredSkills.isEmpty) return 'Add at least one required skill.';
    if (salaryMin != null && salaryMax != null && salaryMin! > salaryMax!) {
      return 'The minimum salary is higher than the maximum.';
    }
    return null;
  }
}

/// Cleans a list of skill tags: trimmed, no empties, no duplicates (any case).
List<String> cleanSkills(Iterable<String> raw) {
  final seen = <String>{};
  return [
    for (final s in raw.map((e) => e.trim()))
      if (s.isNotEmpty && seen.add(s.toLowerCase())) s,
  ];
}

/// ViewModel of the job post form: create a post or save changes to one.
class JobPostFormViewModel extends ActionViewModel {
  /// Saves the post. Returns the saved job id, or null when nothing was saved.
  Future<String?> save(JobPostInput input, {Job? existing}) async {
    final problem = input.validate();
    if (problem != null) {
      state = AsyncError(Failure.validation(problem), StackTrace.current);
      return null;
    }
    final uid = ref.read(currentUserIdProvider);
    final profile = ref.read(currentProfileProvider).value;
    if (uid == null || profile == null) return null;
    final repo = ref.read(jobPostRepositoryProvider);
    String? id;
    await run(() async {
      if (existing != null) {
        final updated = existing.copyWith(
          title: input.title.trim(),
          location: input.location.trim(),
          employmentType: input.employmentType,
          description: input.description.trim(),
          requirements: cleanSkills(input.requiredSkills),
          niceToHave: cleanSkills(input.niceToHave),
          salaryMin: input.salaryMin,
          salaryMax: input.salaryMax,
          clearSalary: input.salaryMin == null && input.salaryMax == null,
          latitude: input.latitude,
          longitude: input.longitude,
          clearPosition: input.latitude == null || input.longitude == null,
        );
        id = existing.jobId;
        return repo.updatePost(updated);
      }
      final r = await repo.createPost(
        Job(
          jobId: '',
          title: input.title.trim(),
          company: profile.displayCompany,
          location: input.location.trim(),
          source: JobSource.employer,
          employerId: uid,
          employmentType: input.employmentType,
          description: input.description.trim(),
          requirements: cleanSkills(input.requiredSkills),
          niceToHave: cleanSkills(input.niceToHave),
          salaryMin: input.salaryMin,
          salaryMax: input.salaryMax,
          latitude: input.latitude,
          longitude: input.longitude,
        ),
      );
      id = r.valueOrNull?.jobId;
      return r;
    });
    return id;
  }
}

final jobPostFormViewModelProvider =
    NotifierProvider.autoDispose<JobPostFormViewModel, AsyncValue<void>>(JobPostFormViewModel.new);

/// One of the employer's posts, live.
final employerPostProvider = StreamProvider.family<Job?, String>(
  (ref, id) => ref.watch(jobPostRepositoryProvider).watchPost(id),
);

/// ViewModel of one post: its applicants and the close/reopen/delete actions.
class JobPostDetailsViewModel extends Notifier<AsyncValue<Job?>> {
  JobPostDetailsViewModel(this.jobId);

  final String jobId;

  @override
  AsyncValue<Job?> build() => ref.watch(employerPostProvider(jobId));

  Future<Result<void>> setOpen(bool open) => ref
      .read(jobPostRepositoryProvider)
      .setStatus(jobId, open ? JobStatus.open : JobStatus.closed);

  Future<Result<void>> delete() => ref.read(jobPostRepositoryProvider).deletePost(jobId);
}

final jobPostDetailsViewModelProvider =
    NotifierProvider.family<JobPostDetailsViewModel, AsyncValue<Job?>, String>(
      JobPostDetailsViewModel.new,
    );

/// Applicants of one post (for the details screen). Views call this in
/// build: it watches the employer's applications directly. (A derived
/// provider here was refreshed during a build while signing out, which
/// Flutter does not allow.)
List<JobApplication> watchPostApplicants(WidgetRef ref, String jobId) =>
    (ref.watch(employerApplicationsProvider).value ?? const <JobApplication>[])
        .where((a) => a.jobId == jobId)
        .toList();

/// ViewModel of one applicant: their application and resume snapshot, and
/// the employer's status and notes.
class ApplicantDetailsViewModel extends Notifier<AsyncValue<JobApplication?>> {
  ApplicantDetailsViewModel(this.applicationId);

  final String applicationId;

  @override
  AsyncValue<JobApplication?> build() => ref
      .watch(employerApplicationsProvider)
      .whenData((l) => l.where((a) => a.applicationId == applicationId).firstOrNull);

  Future<Result<void>> update({required ApplicationStatus status, required String notes}) async {
    final before = state.value?.status;
    final r = await ref
        .read(applicationRepositoryProvider)
        .updateByEmployer(
          applicationId: applicationId,
          status: status,
          employerNotes: notes.trim(),
        );
    // A new status is pushed to the job seeker's phones (push Worker).
    if (r.isOk && before != status) {
      ref.read(pushTriggerProvider).statusChanged(applicationId).ignore();
    }
    return r;
  }
}

final applicantDetailsViewModelProvider = NotifierProvider.autoDispose
    .family<ApplicantDetailsViewModel, AsyncValue<JobApplication?>, String>(
      ApplicantDetailsViewModel.new,
    );
