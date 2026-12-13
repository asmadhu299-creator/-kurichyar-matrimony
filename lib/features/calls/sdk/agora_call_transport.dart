import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:permission_handler/permission_handler.dart';
import 'call_transport.dart';

/// Optional Agora RTC transport adapter used only when `AGORA_APP_ID` is explicitly configured.
class AgoraCallTransport implements CallTransport {
  final String appId;
  RtcEngine? _engine;
  int? _remoteUid;
  bool _initialized = false;

  AgoraCallTransport({required this.appId});

  @override
  String get engineLabel => 'Agora Live';

  @override
  bool get isLiveMediaActive => _initialized;

  @override
  Future<void> connect({
    required String sessionId,
    required String localUserId,
    required bool isVideo,
    required bool startMuted,
    required bool startSpeaker,
    required CallTransportCallbacks callbacks,
  }) async {
    try {
      await [Permission.microphone, if (isVideo) Permission.camera].request();
      final engine = createAgoraRtcEngine();
      _engine = engine;
      await engine.initialize(RtcEngineContext(
        appId: appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ));
      engine.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (_, __) {
          _initialized = true;
          callbacks.onLocalJoined?.call();
        },
        onUserJoined: (_, remoteUid, __) {
          _remoteUid = remoteUid;
          callbacks.onRemoteJoined?.call('$remoteUid');
        },
        onUserOffline: (_, __, ___) {
          _remoteUid = null;
          callbacks.onRemoteLeft?.call('remote_offline');
        },
        onError: (err, msg) => callbacks.onStatusMessage?.call('RTC Notice ($err): $msg'),
      ));
      await engine.enableAudio();
      await engine.setEnableSpeakerphone(startSpeaker);
      if (isVideo) {
        await engine.enableVideo();
        await engine.startPreview();
      } else {
        await engine.disableVideo();
      }
      await engine.joinChannel(
        token: '',
        channelId: sessionId,
        uid: 0,
        options: ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          channelProfile: ChannelProfileType.channelProfileCommunication,
          publishCameraTrack: isVideo,
          publishMicrophoneTrack: !startMuted,
          autoSubscribeAudio: true,
          autoSubscribeVideo: isVideo,
        ),
      );
      _initialized = true;
    } catch (e) {
      debugPrint('[AgoraCallTransport] Safe fallback on init error: $e');
      callbacks.onStatusMessage?.call('സേഫ്റ്റി മോഡ് സജീവം');
    }
  }

  @override
  Future<void> setMuted(bool muted) async {
    try { await _engine?.muteLocalAudioStream(muted); } catch (_) {}
  }

  @override
  Future<void> setSpeaker(bool enabled) async {
    try { await _engine?.setEnableSpeakerphone(enabled); } catch (_) {}
  }

  @override
  Future<void> setCameraOff(bool off) async {
    try {
      await _engine?.muteLocalVideoStream(off);
      if (off) { await _engine?.stopPreview(); } else { await _engine?.startPreview(); }
    } catch (_) {}
  }

  @override
  Future<void> switchCamera() async {
    try { await _engine?.switchCamera(); } catch (_) {}
  }

  @override
  Widget? buildRemoteVideoView(String sessionId) {
    if (_engine == null || _remoteUid == null || !_initialized) return null;
    return AgoraVideoView(
      controller: VideoViewController.remote(
        rtcEngine: _engine!,
        canvas: VideoCanvas(uid: _remoteUid, renderMode: RenderModeType.renderModeHidden),
        connection: RtcConnection(channelId: sessionId),
      ),
    );
  }

  @override
  Widget? buildLocalVideoPreview() {
    if (_engine == null || !_initialized) return null;
    return AgoraVideoView(
      controller: VideoViewController(
        rtcEngine: _engine!,
        canvas: const VideoCanvas(uid: 0, renderMode: RenderModeType.renderModeHidden),
      ),
    );
  }

  @override
  Future<void> dispose() async {
    final e = _engine;
    _engine = null;
    _initialized = false;
    try { await e?.leaveChannel(); await e?.release(); } catch (_) {}
  }
}
