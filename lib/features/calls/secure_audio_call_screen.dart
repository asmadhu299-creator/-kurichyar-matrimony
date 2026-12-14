import 'package:flutter/material.dart';
import 'controllers/secure_call_controller.dart';
import 'services/daily_call_limit_service.dart';
import 'widgets/call_controls_bar.dart';
import 'widgets/call_header_bar.dart';
import 'widgets/call_video_stage.dart';

/// Privacy-enforced 1-to-1 Audio & Video Call screen with hidden numbers,
/// Accept-Before-Connect, Daily 5-minute limit, and voice privacy guard.
class SecureAudioCallScreen extends StatefulWidget {
  final String currentUserId;
  final String targetUserId;
  final String targetUserName;
  final bool isCaller;
  final bool isAdmin;
  final int maxDurationMinutes;
  final int? maxDurationSeconds;
  final String? callId;
  final String callType;

  const SecureAudioCallScreen({
    super.key,
    required this.currentUserId,
    required this.targetUserId,
    required this.targetUserName,
    this.isCaller = true,
    this.isAdmin = false,
    this.maxDurationMinutes = 5,
    this.maxDurationSeconds,
    this.callId,
    this.callType = 'audio',
  });

  @override
  State<SecureAudioCallScreen> createState() => _SecureAudioCallScreenState();
}

class _SecureAudioCallScreenState extends State<SecureAudioCallScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  late final Animation<double> _pulseAnim;
  late final SecureCallController _controller;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.9, end: 1.1).animate(_pulse);

    final rawMax = widget.maxDurationSeconds ?? (widget.maxDurationMinutes * 60);
    final effectiveMax = widget.isAdmin
        ? rawMax.clamp(1, 3600)
        : rawMax.clamp(1, DailyCallLimitService.maxDailySeconds);

    _controller = SecureCallController(
      currentUserId: widget.currentUserId,
      targetUserId: widget.targetUserId,
      targetUserName: widget.targetUserName,
      callId: widget.callId,
      callType: widget.callType,
      isCaller: widget.isCaller,
      isAdmin: widget.isAdmin,
      maxSeconds: effectiveMax,
    );
    _controller.onCallClosed = _handleCallClosed;
    _controller.init();
  }

  void _handleCallClosed(String reason) {
    if (!mounted) return;
    if (reason.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(reason),
          backgroundColor: reason.contains('അനുവാദമില്ല') || reason.contains('അനുവദനീയമല്ല')
              ? Colors.red.shade900
              : Colors.indigo,
          duration: const Duration(seconds: 3),
        ),
      );
    }
    Future.delayed(const Duration(milliseconds: 450), () {
      if (mounted && Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  void dispose() {
    _controller.onCallClosed = null;
    _controller.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _controller.endCall(reason: 'കോൾ അവസാനിച്ചു');
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0F1D),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              final c = _controller;
              final isVideo = widget.callType == 'video';
              return Column(
                children: [
                  CallHeaderBar(
                    isRinging: c.isRinging,
                    isVideo: isVideo,
                    isConnected: c.isConnected,
                    remainingSeconds: c.remainingSeconds,
                    ringingSeconds: c.ringingSeconds,
                    engineLabel: c.engineLabel,
                  ),
                  Expanded(
                    child: Center(
                      child: CallVideoStage(
                        displayName: c.displayName,
                        isRinging: c.isRinging,
                        isVideo: isVideo,
                        isCameraOff: c.isCameraOff,
                        isSosTriggered: c.sosTriggered,
                        statusNotice: c.statusNotice,
                        privacyAlert: c.privacyAlert,
                        remoteVideoView: c.remoteVideoView,
                        localVideoPreview: c.localVideoPreview,
                        pulseAnimation: _pulseAnim,
                      ),
                    ),
                  ),
                  CallControlsBar(
                    isRinging: c.isRinging,
                    isVideo: isVideo,
                    isAdmin: widget.isAdmin,
                    isMuted: c.isMuted,
                    isOnHold: c.isOnHold,
                    isCameraOff: c.isCameraOff,
                    isSpeakerOn: c.isSpeakerOn,
                    sosTriggered: c.sosTriggered,
                    onToggleMute: _controller.toggleMute,
                    onToggleHold: _controller.toggleHold,
                    onSwitchCamera: _controller.switchCamera,
                    onToggleCamera: _controller.toggleCamera,
                    onToggleSpeaker: _controller.toggleSpeaker,
                    onEndCall: () => _controller.endCall(reason: 'കോൾ അവസാനിച്ചു'),
                    onTriggerSos: _controller.triggerSos,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
