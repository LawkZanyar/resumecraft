import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../shared/data/fakes/fake_application_repository.dart';
import '../../../shared/domain/domain.dart';
import 'firestore_application_repository.dart';

/// Applications: in-memory samples with `USE_FAKES=true`, Firestore otherwise.
final applicationRepositoryProvider = Provider<ApplicationRepository>(
  (ref) => AppConfig.useFakes
      ? FakeApplicationRepository()
      : FirestoreApplicationRepository(FirebaseFirestore.instance),
);
