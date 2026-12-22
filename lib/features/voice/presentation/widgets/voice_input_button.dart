import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/permissions/permission_flow.dart';
import '../../../../core/permissions/permission_service.dart';
import '../viewmodels/speech_view_model.dart';

/// Microphone button with live transcription. Each finished phrase is
/// appended to [controller], which stays editable.
class VoiceInputButton extends ConsumerWidget {
  const VoiceInputButton({super.key, required this.controller, this.large = false});

  final TextEditingController controller;
  final bool large;

  void _append(String text) {
    final current = controller.text.trimRight();
    final sentence = text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
    controller.text = current.isEmpty ? sentence : '$current. $sentence';
    controller.selection = TextSelection.collapsed(offset: controller.text.length);
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final speech = ref.read(speechControllerProvider.notifier);
    if (ref.read(speechControllerProvider).isListening) {
      await speech.stop();
      return;
    }
    final allowed = await ensurePermission(context, ref, AppPermission.microphone);
    if (!allowed) return;
    await speech.start(_append);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(speechControllerProvider);
    final scheme = Theme.of(context).colorScheme;
    final listening = s.isListening;
    final size = large ? 96.0 : 56.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: listening ? 'Stop recording' : 'Start recording',
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: listening ? scheme.error : scheme.secondary,
              boxShadow: listening
                  ? [
                      BoxShadow(
                        color: scheme.error.withValues(alpha: 0.35),
                        blurRadius: 24,
                        spreadRadius: 4,
                      ),
                    ]
                  : null,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: const Key('mic_button'),
                customBorder: const CircleBorder(),
                onTap: () => _toggle(context, ref),
                child: Icon(
                  listening ? Icons.stop_rounded : Icons.mic_rounded,
                  color: Colors.white,
                  size: size * 0.45,
                ),
              ),
            ),
          ),
        ),
        AppSpacing.gapSm,
        Text(
          switch (s.status) {
            SpeechStatus.starting => 'Starting…',
            SpeechStatus.listening => s.partial.isEmpty ? 'Listening… tap to stop' : s.partial,
            SpeechStatus.unavailable || SpeechStatus.error => s.message ?? 'Speech is unavailable.',
            SpeechStatus.idle =>
              large ? 'Tap to speak. Recording stops after a pause.' : 'Answer by voice',
          },
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: s.status == SpeechStatus.error ? scheme.error : null,
          ),
        ),
      ],
    );
  }
}
