import 'package:flutter/material.dart';

/// Overflow-safe bottom media & SOS controls bar for [SecureAudioCallScreen].
class CallControlsBar extends StatelessWidget {
  final bool isRinging;
  final bool isVideo;
  final bool isAdmin;
  final bool isMuted;
  final bool isOnHold;
  final bool isCameraOff;
  final bool isSpeakerOn;
  final bool sosTriggered;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleHold;
  final VoidCallback onSwitchCamera;
  final VoidCallback onToggleCamera;
  final VoidCallback onToggleSpeaker;
  final VoidCallback onEndCall;
  final VoidCallback onTriggerSos;

  const CallControlsBar({
    super.key,
    required this.isRinging,
    required this.isVideo,
    required this.isAdmin,
    required this.isMuted,
    required this.isOnHold,
    required this.isCameraOff,
    required this.isSpeakerOn,
    required this.sosTriggered,
    required this.onToggleMute,
    required this.onToggleHold,
    required this.onSwitchCamera,
    required this.onToggleCamera,
    required this.onToggleSpeaker,
    required this.onEndCall,
    required this.onTriggerSos,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isAdmin && !isRinging)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ElevatedButton.icon(
                onPressed: sosTriggered ? null : onTriggerSos,
                icon: const Icon(Icons.warning_amber_rounded, size: 18),
                label: Text(
                  sosTriggered ? 'SOS അയച്ചു' : 'അടിയന്തിര SOS',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: sosTriggered ? Colors.grey.shade800 : Colors.red.shade700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              _btn(
                icon: isMuted ? Icons.mic_off : Icons.mic,
                bg: isMuted ? Colors.red.shade900 : Colors.white24,
                onTap: isRinging ? null : onToggleMute,
              ),
              _btn(
                icon: isOnHold ? Icons.pause_circle_filled : Icons.pause_circle_outline,
                bg: isOnHold ? Colors.amber.shade900 : Colors.white24,
                onTap: isRinging ? null : onToggleHold,
              ),
              if (isVideo && !isRinging)
                _btn(icon: Icons.flip_camera_ios, bg: Colors.white24, onTap: onSwitchCamera),
              if (isVideo && !isRinging)
                _btn(
                  icon: isCameraOff ? Icons.videocam_off : Icons.videocam,
                  bg: isCameraOff ? Colors.red.shade900 : Colors.white24,
                  onTap: onToggleCamera,
                ),
              IconButton.filled(
                iconSize: 30,
                onPressed: onEndCall,
                icon: const Icon(Icons.call_end),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(16),
                ),
              ),
              _btn(
                icon: isSpeakerOn ? Icons.volume_up : Icons.volume_off,
                bg: isSpeakerOn ? Colors.blue.shade900 : Colors.white24,
                onTap: isRinging ? null : onToggleSpeaker,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _btn({required IconData icon, required Color bg, required VoidCallback? onTap}) {
    return IconButton.filledTonal(
      iconSize: 24,
      onPressed: onTap,
      icon: Icon(icon),
      style: IconButton.styleFrom(backgroundColor: bg, foregroundColor: Colors.white, padding: const EdgeInsets.all(13)),
    );
  }
}
