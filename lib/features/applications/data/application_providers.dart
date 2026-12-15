import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/data/fakes/fake_application_repository.dart';
import '../../../shared/domain/domain.dart';

/// The tracker's applications (labeled samples; Firestore arrives in Sprint 2).
final applicationRepositoryProvider = Provider<ApplicationRepository>(
  (ref) => FakeApplicationRepository(),
);

/// Applications sent to an employer's posts. Sprint 1 shows labeled sample
/// applicants in both modes; Sprint 2 (in-app apply) switches to the live
/// repository together with the rules that let employers read them.
final employerApplicationRepositoryProvider = Provider<ApplicationRepository>(
  (ref) => FakeApplicationRepository(),
);
