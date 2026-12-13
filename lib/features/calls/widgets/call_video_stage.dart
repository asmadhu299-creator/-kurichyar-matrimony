import 'package:flutter/material.dart';

/// Center media/avatar stage for [SecureAudioCallScreen] with masked name & privacy notice.
class CallVideoStage extends StatelessWidget {
  final String displayName;
  final bool isRinging;
  final bool isVideo;
  final bool isCameraOff;
  final bool isSosTriggered;
  final String? statusNotice;
  final String? privacyAlert;
  final Widget? remoteVideoView;
  final Widget? localVideoPreview;
  final Animation<double> pulseAnimation;

  const CallVideoStage({
    super.key,
    required this.displayName,
    required this.isRinging,
    required this.isVideo,
    required this.isCameraOff,
    required this.isSosTriggered,
    required this.pulseAnimation,
    this.statusNotice,
    this.privacyAlert,
    this.remoteVideoView,
    this.localVideoPreview,
  });

  @override
  Widget build(BuildContext context) {
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isRinging && isVideo && !isCameraOff && (remoteVideoView != null || localVideoPreview != null))
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300, maxHeight: 330),
              child: AspectRatio(
                aspectRatio: 300 / 330,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.greenAccent, width: 2),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: remoteVideoView ?? localVideoPreview ?? const SizedBox.shrink(),
                        ),
                      ),
                    ),
                    if (remoteVideoView != null && localVideoPreview != null)
                      Positioned(
                        right: 10, bottom: 10, width: 84, height: 110,
                        child: ClipRRect(borderRadius: BorderRadius.circular(10), child: localVideoPreview!),
                      ),
                  ],
                ),
              ),
            )
          else
            ScaleTransition(
              scale: isRinging ? pulseAnimation : const AlwaysStoppedAnimation(1.0),
              child: CircleAvatar(
                radius: 56,
                backgroundColor: isRinging ? Colors.amber.shade800 : Colors.deepPurple.shade700,
                child: Text(initial, style: const TextStyle(fontSize: 44, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            displayName,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(
            isRinging
                ? 'മറുപടിക്ക് കാത്തിരിക്കുന്നു (Accept ചെയ്താലേ കണക്ട് ആകൂ)'
                : (isSosTriggered ? '🚨 SOS സുരക്ഷാ അലർട്ട് സജീവം' : (statusNotice ?? 'ഫോൺ നമ്പറുകൾ മറച്ചിരിക്കുന്നു • Privacy Guard സജീവം')),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: isRinging ? Colors.amber : Colors.white70),
          ),
          if (privacyAlert != null && privacyAlert!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.red.shade900.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.redAccent),
              ),
              child: Text(privacyAlert!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12)),
            ),
          ],
        ],
      ),
    );
  }
}
