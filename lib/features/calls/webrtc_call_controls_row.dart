import 'package:flutter/material.dart';

/// Mute, Hangup, and Speaker buttons row for WebRtcIncomingCallScreen.
class WebRtcCallControlsRow extends StatelessWidget {
  final bool isMuted;
  final bool speakerOn;
  final VoidCallback onToggleMute;
  final VoidCallback onHangup;
  final VoidCallback onToggleSpeaker;

  const WebRtcCallControlsRow({
    super.key,
    required this.isMuted,
    required this.speakerOn,
    required this.onToggleMute,
    required this.onHangup,
    required this.onToggleSpeaker,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton.filled(
          iconSize: 28,
          style: IconButton.styleFrom(backgroundColor: isMuted ? Colors.red : Colors.white12, padding: const EdgeInsets.all(16)),
          icon: Icon(isMuted ? Icons.mic_off : Icons.mic, color: Colors.white),
          onPressed: onToggleMute,
        ),
        const SizedBox(width: 24),
        IconButton.filled(
          iconSize: 32,
          style: IconButton.styleFrom(backgroundColor: Colors.red, padding: const EdgeInsets.all(18)),
          icon: const Icon(Icons.call_end, color: Colors.white),
          onPressed: onHangup,
        ),
        const SizedBox(width: 24),
        IconButton.filled(
          iconSize: 28,
          style: IconButton.styleFrom(backgroundColor: speakerOn ? Colors.blue : Colors.white12, padding: const EdgeInsets.all(16)),
          icon: Icon(speakerOn ? Icons.volume_up : Icons.volume_down, color: Colors.white),
          onPressed: onToggleSpeaker,
        ),
      ],
    );
  }
}
