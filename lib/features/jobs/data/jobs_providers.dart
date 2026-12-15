import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../shared/data/fakes/fake_job_post_repository.dart';
import '../../../shared/data/fakes/fake_job_repository.dart';
import '../../../shared/domain/domain.dart';
import 'firestore_job_post_repository.dart';
import 'firestore_job_repository.dart';
import 'jooble_job_repository.dart';

/// - `USE_FAKES=true`: in-memory sample jobs.
/// - Otherwise: the `jobs` collection (seeded sample jobs) and, when
///   `JOB_PROXY_URL` is set, live Jooble listings with the sample fallback.
final jobRepositoryProvider = Provider<JobRepository>((ref) {
  if (AppConfig.useFakes) return FakeJobRepository();
  final sample = FirestoreJobRepository(FirebaseFirestore.instance);
  if (AppConfig.jobProxyUrl.isEmpty) return sample;
  return JoobleJobRepository(proxyUrl: AppConfig.jobProxyUrl, fallback: sample);
});

/// Employer job posts: labeled sample posts with `USE_FAKES=true`,
/// the `jobs` collection otherwise.
final jobPostRepositoryProvider = Provider<JobPostRepository>(
  (ref) => AppConfig.useFakes
      ? FakeJobPostRepository()
      : FirestoreJobPostRepository(FirebaseFirestore.instance),
);
