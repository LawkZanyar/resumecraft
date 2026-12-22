import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/speech_service.dart';
import '../../data/voice_providers.dart';

enum SpeechStatus { idle, starting, listening, unavailable, error }

class SpeechState {
  const SpeechState({this.status = SpeechStatus.idle, this.partial = '', this.message});

  final SpeechStatus status;

  /// Words heard in the current recording that are not final yet.
  final String partial;
  final String? message;

  bool get isListening => status == SpeechStatus.listening || status == SpeechStatus.starting;
}

/// ViewModel of speech input: records speech and hands each finished phrase
/// to [onText]. Pausing is "stop, then record again"; the text is
/// appended, never replaced.
class SpeechViewModel extends Notifier<SpeechState> {
  void Function(String text)? _onText;
  String _lastSent = '';

  void _send(String text) {
    final t = text.trim();
    if (t.isEmpty || t == _lastSent) return;
    _lastSent = t;
    _onText?.call(t);
  }

  @override
  SpeechState build() {
    final service = ref.read(speechServiceProvider);
    ref.onDispose(service.cancel);
    return const SpeechState();
  }

  Future<void> start(void Function(String text) onText) async {
    _onText = onText;
    _lastSent = '';
    final service = ref.read(speechServiceProvider);
    state = const SpeechState(status: SpeechStatus.starting);
    final ready = await service.initialize();
    if (!ready) {
      state = const SpeechState(
        status: SpeechStatus.unavailable,
        message: 'Speech recognition is not available on this device. You can type instead.',
      );
      return;
    }
    await service.start(_onEvent);
    if (state.status == SpeechStatus.starting) {
      state = const SpeechState(status: SpeechStatus.listening);
    }
  }

  void _onEvent(SpeechEvent e) {
    switch (e) {
      case SpeechWords(:final text, :final isFinal):
        if (isFinal) {
          _send(text);
          state = const SpeechState(status: SpeechStatus.idle);
        } else {
          state = SpeechState(status: SpeechStatus.listening, partial: text);
        }
      case SpeechDone():
        if (state.isListening) {
          _send(state.partial);
          state = const SpeechState(status: SpeechStatus.idle);
        }
      case SpeechError(:final message):
        state = SpeechState(status: SpeechStatus.error, message: message);
    }
  }

  /// Stops recording; words heard so far are kept.
  Future<void> stop() async {
    await ref.read(speechServiceProvider).stop();
    _onEvent(const SpeechDone());
  }
}

final speechControllerProvider = NotifierProvider.autoDispose<SpeechViewModel, SpeechState>(
  SpeechViewModel.new,
);
