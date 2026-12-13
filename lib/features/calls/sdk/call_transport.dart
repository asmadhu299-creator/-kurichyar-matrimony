import 'package:flutter/widgets.dart';
import 'agora_call_transport.dart';
import 'call_sdk_config.dart';
import 'pluggable_sdk_transports.dart';

/// Callbacks emitted by an active [CallTransport] implementation.
class CallTransportCallbacks {
  final void Function()? onLocalJoined;
  final void Function(String remoteId)? onRemoteJoined;
  final void Function(String reason)? onRemoteLeft;
  final void Function(String status)? onStatusMessage;
  final void Function(String transcript)? onTranscript;

  const CallTransportCallbacks({
    this.onLocalJoined,
    this.onRemoteJoined,
    this.onRemoteLeft,
    this.onStatusMessage,
    this.onTranscript,
  });
}

/// Pluggable transport interface so 100ms, VideoSDK, Agora, or standby mode can swap cleanly.
abstract class CallTransport {
  String get engineLabel;
  bool get isLiveMediaActive;

  Future<void> connect({
    required String sessionId,
    required String localUserId,
    required bool isVideo,
    required bool startMuted,
    required bool startSpeaker,
    required CallTransportCallbacks callbacks,
  });

  Future<void> setMuted(bool muted);
  Future<void> setSpeaker(bool enabled);
  Future<void> setCameraOff(bool off);
  Future<void> switchCamera();

  Widget? buildRemoteVideoView(String sessionId);
  Widget? buildLocalVideoPreview();

  Future<void> dispose();
}

/// Builds the active [CallTransport] based on [CallSdkConfig] with safe fallback before credentials exist.
class CallTransportFactory {
  CallTransportFactory._();

  static CallTransport create([CallSdkConfig? config]) {
    final resolved = config ?? CallSdkConfig.fromEnvironment();
    switch (resolved.backend) {
      case CallSdkBackend.oneHundredMs:
        return HundredMsCallTransport(resolved);
      case CallSdkBackend.videoSdk:
        return VideoSdkCallTransport(resolved);
      case CallSdkBackend.agora:
        if (resolved.hasLiveCredentials) {
          return AgoraCallTransport(appId: resolved.agoraAppId!);
        }
        return SafeStandbyCallTransport(resolved);
      case CallSdkBackend.sandbox:
        return SafeStandbyCallTransport(resolved);
    }
  }
}
