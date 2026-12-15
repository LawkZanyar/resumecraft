import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../shared/data/fakes/fake_interview_repository.dart';
import '../../../shared/domain/domain.dart';
import 'firestore_interview_repository.dart';

final interviewRepositoryProvider = Provider<InterviewRepository>(
  (ref) => AppConfig.useFakes
      ? FakeInterviewRepository()
      : FirestoreInterviewRepository(FirebaseFirestore.instance),
);
