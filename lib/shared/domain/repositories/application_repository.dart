import '../../../core/errors/result.dart';
import '../entities/job_application.dart';

abstract interface class ApplicationRepository {
  /// A job seeker's applications (tracker).
  Stream<List<JobApplication>> watchApplications(String userId);

  /// In-app applications to an employer's job posts.
  Stream<List<JobApplication>> watchEmployerApplications(String employerId);

  Future<Result<JobApplication>> addApplication(JobApplication application);

  Future<Result<void>> updateApplication(JobApplication application);

  /// Employer side: new status and notes for an in-app application.
  Future<Result<void>> updateByEmployer({
    required String applicationId,
    required ApplicationStatus status,
    required String employerNotes,
  });

  Future<Result<void>> deleteApplication(String applicationId);

  Future<Result<void>> deleteAllForUser(String userId);
}
