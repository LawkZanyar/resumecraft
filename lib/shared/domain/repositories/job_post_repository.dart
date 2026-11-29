import '../../../core/errors/result.dart';
import '../entities/job.dart';

/// Job posts written by employer accounts (Sprint 2). Stored in `jobs` next
/// to the read-only sample jobs, with an `employerId` and a status.
abstract interface class JobPostRepository {
  /// Open posts from every employer, newest first (what job seekers see).
  Stream<List<Job>> watchOpenPosts();

  /// One employer's posts, open and closed, newest first.
  Stream<List<Job>> watchEmployerPosts(String employerId);

  Stream<Job?> watchPost(String jobId);

  Future<Result<Job>> createPost(Job job);

  Future<Result<void>> updatePost(Job job);

  Future<Result<void>> setStatus(String jobId, JobStatus status);

  Future<Result<void>> deletePost(String jobId);
}
