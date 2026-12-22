import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Events from the speech recognizer.
sealed class SpeechEvent {
  const SpeechEvent();
}

class SpeechWords extends SpeechEvent {
  const SpeechWords(this.text, {required this.isFinal});
  final String text;
  final bool isFinal;
}

/// Listening stopped (silence timeout, time limit or stop()).
class SpeechDone extends SpeechEvent {
  const SpeechDone();
}

class SpeechError extends SpeechEvent {
  const SpeechError(this.message, {this.permanent = false});
  final String message;
  final bool permanent;
}

/// English speech-to-text on the device (speech_to_text plugin).
abstract interface class SpeechService {
  /// False when the device has no speech recognizer.
  Future<bool> initialize();

  Future<void> start(void Function(SpeechEvent event) onEvent);

  Future<void> stop();

  Future<void> cancel();
}

class DeviceSpeechService implements SpeechService {
  DeviceSpeechService({
    this.listenFor = const Duration(minutes: 2),
    this.pauseFor = const Duration(seconds: 6),
  });

  /// Longest single recording.
  final Duration listenFor;

  /// Silence that ends a recording automatically.
  final Duration pauseFor;

  final SpeechToText _stt = SpeechToText();
  void Function(SpeechEvent)? _onEvent;
  bool? _ready;

  static String _message(SpeechRecognitionError e) => switch (e.errorMsg) {
    'error_no_match' || 'error_speech_timeout' => "I didn't catch that. Try speaking again.",
    'error_network' ||
    'error_network_timeout' => 'Speech recognition needs a connection on this device.',
    'error_audio' => 'The microphone could not be used.',
    'error_permission' || 'error_insufficient_permissions' => 'Microphone access was denied.',
    'error_busy' => 'The speech service is busy. Try again in a moment.',
    _ => 'Speech recognition stopped unexpectedly.',
  };

  @override
  Future<bool> initialize() async {
    return _ready ??= await _stt.initialize(
      onError: (e) => _onEvent?.call(SpeechError(_message(e), permanent: e.permanent)),
      onStatus: (s) {
        if (s == SpeechToText.doneStatus || s == SpeechToText.notListeningStatus) {
          _onEvent?.call(const SpeechDone());
        }
      },
    );
  }

  @override
  Future<void> start(void Function(SpeechEvent event) onEvent) async {
    _onEvent = onEvent;
    final locales = await _stt.locales();
    final english = locales.where((l) => l.localeId.toLowerCase().startsWith('en')).firstOrNull;
    await _stt.listen(
      onResult: (SpeechRecognitionResult r) =>
          onEvent(SpeechWords(r.recognizedWords, isFinal: r.finalResult)),
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: true,
        listenFor: listenFor,
        pauseFor: pauseFor,
        localeId: english?.localeId,
      ),
    );
  }

  @override
  Future<void> stop() => _stt.stop();

  @override
  Future<void> cancel() => _stt.cancel();
}
