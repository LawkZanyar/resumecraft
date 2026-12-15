import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/data/fakes/fake_job_post_repository.dart';
import '../../../shared/data/fakes/fake_job_repository.dart';
import '../../../shared/domain/domain.dart';

/// The labeled sample job database (Firestore and live listings come in Sprint 2).
final jobRepositoryProvider = Provider<JobRepository>((ref) => FakeJobRepository());

/// Employer job posts. Sprint 1 shows the labeled sample posts in both modes;
/// the Firestore version arrives with job post CRUD in Sprint 2.
final jobPostRepositoryProvider = Provider<JobPostRepository>((ref) => FakeJobPostRepository());
