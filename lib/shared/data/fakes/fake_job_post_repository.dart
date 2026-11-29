import 'dart:async';

import '../../domain/domain.dart';
import '../sample/sample_employer.dart';
import 'fake_stream.dart';

/// In-memory employer job posts, seeded with the sample employer's posts.
class FakeJobPostRepository implements JobPostRepository {
  FakeJobPostRepository({bool seedSamples = true, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    if (seedSamples) {
      for (final j in sampleEmployerPosts) {
        _posts[j.jobId] = j;
      }
    }
  }

  final DateTime Function() _clock;
  final Map<String, Job> _posts = {};
  final StreamController<void> _changes = StreamController.broadcast();
  int _nextId = 1;

  List<Job> _sorted(bool Function(Job j) test) =>
      _posts.values.where(test).toList()
        ..sort((a, b) => (b.postedAt ?? DateTime(0)).compareTo(a.postedAt ?? DateTime(0)));

  @override
  Stream<List<Job>> watchOpenPosts() =>
      watchWithInitial(() => _sorted((j) => j.isOpen), _changes.stream);

  @override
  Stream<List<Job>> watchEmployerPosts(String employerId) =>
      watchWithInitial(() => _sorted((j) => j.employerId == employerId), _changes.stream);

  @override
  Stream<Job?> watchPost(String jobId) => watchWithInitial(() => _posts[jobId], _changes.stream);

  @override
  Future<Result<Job>> createPost(Job job) async {
    final id = job.jobId.isEmpty ? 'post-${_nextId++}' : job.jobId;
    final now = _clock();
    final saved = Job.fromMap({
      ...job.toMap(),
      'jobId': id,
      'source': JobSource.employer.name,
      'postedAt': now.toUtc().toIso8601String(),
      'updatedAt': now.toUtc().toIso8601String(),
    });
    _posts[id] = saved;
    _changes.add(null);
    return Result.ok(saved);
  }

  @override
  Future<Result<void>> updatePost(Job job) async {
    if (!_posts.containsKey(job.jobId)) return const Result.err(Failure.notFound());
    _posts[job.jobId] = job.copyWith(updatedAt: _clock());
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> setStatus(String jobId, JobStatus status) async {
    final j = _posts[jobId];
    if (j == null) return const Result.err(Failure.notFound());
    _posts[jobId] = j.copyWith(status: status, updatedAt: _clock());
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deletePost(String jobId) async {
    _posts.remove(jobId);
    _changes.add(null);
    return const Result.ok(null);
  }
}
