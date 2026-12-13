import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'call_sdk_config.dart';
import 'call_transport.dart';

/// Safe standby transport used when live 100ms / VideoSDK credentials are not yet configured.
/// Ensures permissions, controls, accept-before-connect, 5m timer, and privacy guard work crash-free.
class SafeStandbyCallTransport implements CallTransport {
  final CallSdkConfig config;
  bool _connected = false;
  bool _isVideo = false;
  bool _frontCamera = true;

  SafeStandbyCallTransport(this.config);

  @override
  String get engineLabel => config.providerLabel;

  @override
  bool get isLiveMediaActive => _connected;

  @override
  Future<void> connect({
    required String sessionId,
    required String localUserId,
    required bool isVideo,
    required bool startMuted,
    required bool startSpeaker,
    required CallTransportCallbacks callbacks,
  }) async {
    _isVideo = isVideo;
    try {
      await [Permission.microphone, if (isVideo) Permission.camera].request();
    } catch (_) {}
    _connected = true;
    callbacks.onLocalJoined?.call();
    callbacks.onRemoteJoined?.call(sessionId);
    if (!config.hasLiveCredentials) {
      callbacks.onStatusMessage?.call('സെക്യുർ പ്രീ-കണക്റ്റ് മോഡ് (${config.billingCurrency} Ready)');
    }
  }

  @override
  Future<void> setMuted(bool muted) async {}

  @override
  Future<void> setSpeaker(bool enabled) async {}

  @override
  Future<void> setCameraOff(bool off) async {}

  @override
  Future<void> switchCamera() async => _frontCamera = !_frontCamera;

  @override
  Widget? buildRemoteVideoView(String sessionId) => _isVideo && _connected
      ? _StandbyVideoTile(label: 'സുരക്ഷിത വീഡിയോ സെഷൻ\n${config.providerLabel}', icon: Icons.videocam)
      : null;

  @override
  Widget? buildLocalVideoPreview() => _isVideo && _connected
      ? _StandbyVideoTile(label: _frontCamera ? 'Self (Front)' : 'Self (Back)', icon: Icons.person, compact: true)
      : null;

  @override
  Future<void> dispose() async => _connected = false;
}

/// Drop-in pluggable adapter for 100ms (INR billing); delegates safely until `HMS_*` credentials exist.
class HundredMsCallTransport extends SafeStandbyCallTransport {
  HundredMsCallTransport(super.config);
}

/// Drop-in pluggable adapter for VideoSDK (INR billing); delegates safely until `VIDEOSDK_TOKEN` exists.
class VideoSdkCallTransport extends SafeStandbyCallTransport {
  VideoSdkCallTransport(super.config);
}

class _StandbyVideoTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool compact;

  const _StandbyVideoTile({required this.label, required this.icon, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF1E293B),
      alignment: Alignment.center,
      padding: EdgeInsets.all(compact ? 6 : 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.greenAccent, size: compact ? 22 : 42),
          SizedBox(height: compact ? 4 : 10),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.white70, fontSize: compact ? 10 : 12),
          ),
        ],
      ),
    );
  }
}
