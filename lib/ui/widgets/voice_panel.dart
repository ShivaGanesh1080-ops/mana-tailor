import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../flow/conversation.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import 'buttons.dart';
import 'thread_wave.dart';
import 'words.dart';

/// Microphone, moving thread and the words heard so far.
class VoicePanel extends StatelessWidget {
  const VoicePanel({
    super.key,
    required this.phase,
    required this.level,
    required this.partial,
    required this.available,
    required this.onMic,
    this.large = false,
  });

  final VoicePhase phase;
  final ValueListenable<double> level;
  final ValueListenable<String> partial;
  final bool available;
  final VoidCallback onMic;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final listening = phase == VoicePhase.listening;
    final status = switch (phase) {
      VoicePhase.listening => T.micListening,
      VoicePhase.speaking => T.micSpeaking,
      VoicePhase.idle => available ? T.micSpeak : T.micOff,
    };
    final mic = MicButton(
      size: large ? 156 : 88,
      onPressed: onMic,
      label: context.t(listening ? T.micListening : T.micSpeak),
      icon: listening
          ? Icons.graphic_eq_rounded
          : available
          ? Icons.mic_rounded
          : Icons.mic_off_rounded,
      color: listening
          ? AppColors.peacock
          : available
          ? AppColors.maroon
          : const Color(0xFF75665B),
    );
    final words = Semantics(
      liveRegion: true,
      child: ValueListenableBuilder(
        valueListenable: partial,
        builder: (context, heard, _) => Words(
          heard.isEmpty ? context.t(status) : '“$heard”',
          textAlign: large ? TextAlign.center : TextAlign.start,
          style: heard.isEmpty
              ? AppText.body.copyWith(color: AppColors.inkSoft)
              : AppText.label.copyWith(color: AppColors.peacock),
        ),
      ),
    );
    if (large) {
      return Column(
        children: [
          mic,
          const SizedBox(height: 10),
          SizedBox(
            height: 72,
            width: double.infinity,
            child: ThreadWave(level: level, active: listening),
          ),
          const SizedBox(height: 4),
          words,
        ],
      );
    }
    return Row(
      children: [
        mic,
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 44,
                child: ThreadWave(level: level, active: listening),
              ),
              words,
            ],
          ),
        ),
      ],
    );
  }
}
