import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/data/fakes/fake_resume_repository.dart';
import '../../../shared/domain/domain.dart';

/// Resumes: in-memory samples (Firestore arrives in Sprint 2).
final resumeRepositoryProvider = Provider<ResumeRepository>((ref) => FakeResumeRepository());
