import 'package:firebase_ai/firebase_ai.dart';

import '../../../core/config/app_config.dart';
import '../prompts/prompt_registry.dart';

/// The single place that talks to the model. Kept behind an interface so
/// timeouts, retries, validation and error handling can be tested offline.
abstract interface class AiTextGenerator {
  /// Sends [prompt] and returns the raw JSON text of the reply.
  Future<String?> generateJson(String prompt, Schema schema);
}

/// Gemini Developer API through Firebase AI Logic (protected by App Check).
class FirebaseAiTextGenerator implements AiTextGenerator {
  FirebaseAiTextGenerator({String? model}) : _model = model ?? AppConfig.aiModel;

  final String _model;

  @override
  Future<String?> generateJson(String prompt, Schema schema) async {
    final model = FirebaseAI.googleAI().generativeModel(
      model: _model,
      systemInstruction: Content.system(aiHonestyRules),
      generationConfig: GenerationConfig(
        temperature: 0.3,
        responseMimeType: 'application/json',
        responseSchema: schema,
      ),
    );
    final response = await model.generateContent([Content.text(prompt)]);
    return response.text;
  }
}
