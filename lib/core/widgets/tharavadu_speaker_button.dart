import 'package:flutter/material.dart';
import '../services/tharavadu_tts_service.dart';

/// Compact high-contrast speaker button that speaks a tharavadu's Malayalam name.
class TharavaduSpeakerButton extends StatelessWidget {
  final String speakKey;
  final String textMl;
  final double iconSize;
  final Color idleColor;
  final Color activeColor;

  const TharavaduSpeakerButton({
    super.key,
    required this.speakKey,
    required this.textMl,
    this.iconSize = 20,
    this.idleColor = const Color(0xFF000080),
    this.activeColor = const Color(0xFFB45309),
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: TharavaduTtsService.instance.activeKey,
      builder: (context, active, _) {
        final isSpeaking = active == speakKey;
        return Material(
          color: isSpeaking
              ? activeColor.withValues(alpha: 0.14)
              : Colors.transparent,
          shape: const CircleBorder(),
          child: IconButton(
            onPressed: () => TharavaduTtsService.instance.toggleSpeak(
              key: speakKey,
              textMl: textMl,
            ),
            icon: Icon(
              isSpeaking ? Icons.graphic_eq_rounded : Icons.volume_up_rounded,
              size: iconSize,
              color: isSpeaking ? activeColor : idleColor,
            ),
            tooltip: textMl,
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            visualDensity: VisualDensity.compact,
          ),
        );
      },
    );
  }
}
