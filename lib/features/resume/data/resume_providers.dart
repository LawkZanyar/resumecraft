import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../shared/data/fakes/fake_resume_repository.dart';
import '../../../shared/domain/domain.dart';
import 'firestore_resume_repository.dart';

/// Resumes: in-memory samples with `USE_FAKES=true`, Firestore otherwise.
final resumeRepositoryProvider = Provider<ResumeRepository>(
  (ref) => AppConfig.useFakes
      ? FakeResumeRepository()
      : FirestoreResumeRepository(FirebaseFirestore.instance),
);
