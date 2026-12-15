import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../shared/domain/domain.dart';
import 'fake_chat_repository.dart';
import 'firestore_chat_repository.dart';

/// Chat: in-memory sample conversation with `USE_FAKES=true`, Firestore otherwise.
final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => AppConfig.useFakes
      ? FakeChatRepository()
      : FirestoreChatRepository(FirebaseFirestore.instance),
);
