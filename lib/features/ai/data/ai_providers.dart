import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/firebase/firebase_bootstrap.dart';
import '../domain/ai_service.dart';
import 'ai_text_generator.dart';
import 'checked_ai_service.dart';
import 'fake_ai_service.dart';
import 'firebase_ai_service.dart';

/// The central AI service, always wrapped in the fabrication check.
///
/// - `USE_FAKES=true`, or the local `demo-` Firebase project: the offline
///   sample engine (labeled "Sample AI result").
/// - A real Firebase project: Gemini through Firebase AI Logic.
final aiServiceProvider = Provider<AiService>((ref) {
  final useSample = AppConfig.useFakes || isDemoFirebaseProject;
  return CheckedAiService(
    useSample ? FakeAiService() : FirebaseAiService(FirebaseAiTextGenerator()),
  );
});
