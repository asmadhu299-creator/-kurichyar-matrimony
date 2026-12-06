// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../../core/services/call_service.dart';
import '../../core/widgets/voiceover_player.dart';

/// Active In-App Audio & Video Call Screen with Agora RTC Engine and Mediated Safe Call Features.
/// Supports Agora RTC media streaming, local/remote AgoraVideoView rendering, camera switch,
/// 30s ringing timeout, call reject, mute/speaker/camera controls, and automatic session cleanup.
class SecureAudioCallScreen extends StatefulWidget {
  final String currentUserId;
  final String targetUserId;
  final String targetUserName;
  final bool isCaller;
  final bool isAdmin;
  final int maxDurationMinutes;
  final String? callId;
  final String callType; // 'audio' or 'video'

  const SecureAudioCallScreen({
    super.key,
    required this.currentUserId,
    required this.targetUserId,
    required this.targetUserName,
    this.isCaller = true,
    this.isAdmin = false,
    this.maxDurationMinutes = 15,
    this.callId,
    this.callType = 'audio',
  });

  @override
  State<SecureAudioCallScreen> createState() => _SecureAudioCallScreenState();
}

class _SecureAudioCallScreenState extends State<SecureAudioCallScreen>
    with TickerProviderStateMixin {
  late int _remainingSeconds;
  Timer? _activeCallTimer;
  Timer? _ringingTimeoutTimer;
  int _ringingSeconds = 30; // 30-Second Ringing Timeout

  String _callState =
      'calling'; // 'calling', 'connected', 'rejected', 'ended', 'timeout'
  bool _isMuted = false;
  bool _isSpeakerOn = true;
  bool _isCameraOff = false;
  bool _sosTriggered = false;
  bool _isOnHold = false;
  final AudioPlayer _holdAudioPlayer = AudioPlayer();
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _holdStatusSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _signalingSub;

  // Agora RTC Engine State
  RtcEngine? _agoraEngine;
  bool _isAgoraInitialized = false;
  int? _remoteUid;
  bool _localUserJoined = false;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  bool _hasPlayedGreeting = false;
  bool _isGreetingPlaying = false;
  final String _greetingText = 'കുറിച്ചർ മാട്രിമോണിയിലേക്ക് സ്വാഗതം';

  String get _agoraAppId =>
      (dotenv.env['AGORA_APP_ID'] ?? 'aab8b8f5a8cd4469ab9f33097e168707').trim();

  String get _channelName =>
      (widget.callId ?? 'call_room').replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');

  /// Plays welcome audio prompt / text-to-speech greeting
  Future<void> _playWelcomeGreeting() async {
    if (_hasPlayedGreeting || !mounted) return;
    _hasPlayedGreeting = true;
    setState(() => _isGreetingPlaying = true);

    try {
      final chimePlayer = AudioPlayer();
      try {
        await chimePlayer.play(AssetSource('audio/in_app_chime.wav'));
      } catch (_) {}

      await VoiceoverPlayer.instance.init();
      await VoiceoverPlayer.instance.speak(_greetingText);
    } catch (e) {
      debugPrint('[CALL_GREETING] Error playing welcome prompt: $e');
    } finally {
      if (mounted) {
        Future.delayed(const Duration(milliseconds: 3200), () {
          if (mounted) {
            setState(() => _isGreetingPlaying = false);
          }
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.maxDurationMinutes * 60;
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(
      begin: 0.9,
      end: 1.1,
    ).animate(_pulseController);

    if (widget.isCaller) {
      _startRingingTimeoutTimer();
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted) _playWelcomeGreeting();
      });
    } else {
      _callState = 'connected';
      _startActiveCallTimer();
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted) _playWelcomeGreeting();
      });
    }

    _listenForRemoteHoldStatus();
    _initAgora();
    _initFirebaseSignaling();
  }

  /// 30-Second Ringing Timeout Timer
  void _startRingingTimeoutTimer() {
    _ringingSeconds = 30;
    _ringingTimeoutTimer?.cancel();
    _ringingTimeoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_callState != 'calling') {
        timer.cancel();
        return;
      }
      if (_ringingSeconds <= 1) {
        timer.cancel();
        _handleRingingTimeout();
      } else {
        if (mounted) {
          setState(() {
            _ringingSeconds--;
          });
        }
      }
    });
  }

  /// Handle Ringing Timeout (No Answer within 30 seconds)
  Future<void> _handleRingingTimeout() async {
    if (_callState != 'calling') return;
    setState(() => _callState = 'timeout');

    if (widget.callId != null) {
      await CallService.instance.timeoutCallSession(
        widget.callId!,
        widget.targetUserId,
      );
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('മറുപടി ലഭിച്ചില്ല (No answer - Call Timed Out)'),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          backgroundColor: Colors.orange.shade800,
          duration: const Duration(seconds: 3),
        ),
      );
      _cleanupAndPop();
    }
  }

  /// Active Connected Call Timer
  void _startActiveCallTimer() {
    _ringingTimeoutTimer?.cancel();
    _activeCallTimer?.cancel();

    if (!_hasPlayedGreeting) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _playWelcomeGreeting();
      });
    }

    _activeCallTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds <= 1) {
        timer.cancel();
        _endCall(
          reason:
              'കോൾ സമയം പൂർത്തിയായി (${widget.maxDurationMinutes} മിനിറ്റ്)',
        );
      } else {
        if (mounted) {
          setState(() {
            _remainingSeconds--;
          });
        }
      }
    });
  }

  /// Initialize Agora RTC Engine, permissions, audio, and video streams
  Future<void> _initAgora() async {
    try {
      debugPrint(
        '[AGORA] Initializing ${widget.callType} call for Channel: $_channelName with App ID: $_agoraAppId',
      );

      // 1. Request microphone and camera permissions
      final statuses = await [
        Permission.microphone,
        Permission.camera,
      ].request();

      if (statuses[Permission.microphone] != PermissionStatus.granted) {
        debugPrint('[AGORA] Warning: Microphone permission was not granted.');
      }
      if (widget.callType == 'video' &&
          statuses[Permission.camera] != PermissionStatus.granted) {
        debugPrint('[AGORA] Warning: Camera permission was not granted.');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'വീഡിയോ കോളിനായി ക്യാമറ അനുമതി നൽകുക (Please grant camera permission)',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }

      // 2. Instantiate and configure Agora RTC Engine
      _agoraEngine = createAgoraRtcEngine();
      await _agoraEngine!.initialize(RtcEngineContext(
        appId: _agoraAppId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ));

      // 3. Register Event Handlers
      _agoraEngine!.registerEventHandler(
        RtcEngineEventHandler(
          onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
            debugPrint(
              '[AGORA] onJoinChannelSuccess: channel=${connection.channelId}, localUid=${connection.localUid}',
            );
            if (mounted) {
              setState(() {
                _localUserJoined = true;
              });
            }
          },
          onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
            debugPrint(
              '[AGORA] onUserJoined: remoteUid=$remoteUid, elapsed=$elapsed',
            );
            if (mounted) {
              setState(() {
                _remoteUid = remoteUid;
                _callState = 'connected';
              });
              _startActiveCallTimer();
            }
          },
          onUserOffline: (RtcConnection connection, int remoteUid, UserOfflineReasonType reason) {
            debugPrint(
              '[AGORA] onUserOffline: remoteUid=$remoteUid, reason=$reason',
            );
            if (mounted) {
              setState(() {
                _remoteUid = null;
              });
              _endCall(reason: 'മറ്റേ വ്യക്തി കോൾ അവസാനിപ്പിച്ചു');
            }
          },
          onConnectionStateChanged: (RtcConnection connection, ConnectionStateType state, ConnectionChangedReasonType reason) {
            debugPrint('[AGORA] ConnectionState: state=$state, reason=$reason');
            if (state == ConnectionStateType.connectionStateConnected && mounted) {
              setState(() {
                _localUserJoined = true;
              });
            }
          },
          onError: (ErrorCodeType err, String msg) {
            debugPrint('[AGORA] RTC Error ($err): $msg');
          },
        ),
      );

      // 4. Configure Audio and Video
      await _agoraEngine!.enableAudio();
      await _agoraEngine!.setAudioProfile(
        profile: AudioProfileType.audioProfileSpeechStandard,
        scenario: AudioScenarioType.audioScenarioDefault,
      );
      await _agoraEngine!.setEnableSpeakerphone(_isSpeakerOn);

      final bool isVideo = widget.callType == 'video';
      if (isVideo) {
        await _agoraEngine!.enableVideo();
        await _agoraEngine!.startPreview();
      } else {
        await _agoraEngine!.disableVideo();
      }

      // 5. Join Channel
      await _agoraEngine!.joinChannel(
        token: '',
        channelId: _channelName,
        uid: 0,
        options: ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          channelProfile: ChannelProfileType.channelProfileCommunication,
          publishCameraTrack: isVideo && !_isCameraOff,
          publishMicrophoneTrack: !_isMuted,
          autoSubscribeAudio: true,
          autoSubscribeVideo: isVideo,
        ),
      );

      if (mounted) {
        setState(() {
          _isAgoraInitialized = true;
        });
      }
    } catch (e, stack) {
      debugPrint('[AGORA] Engine initialization error: $e\n$stack');
    }
  }

  Future<void> _sendSignal(Map<String, dynamic> data) async {
    if (widget.callId == null) return;
    try {
      data['timestamp'] = FieldValue.serverTimestamp();
      await FirebaseFirestore.instance
          .collection('call_rooms')
          .doc(widget.callId)
          .collection('signals')
          .add(data);
    } catch (e) {
      debugPrint('[SIGNALING] Send signal notice: $e');
    }
  }

  void _initFirebaseSignaling() {
    if (widget.callId == null || widget.callId!.isEmpty) return;
    try {
      _signalingSub?.cancel();
      _signalingSub = FirebaseFirestore.instance
          .collection('call_rooms')
          .doc(widget.callId)
          .collection('signals')
          .snapshots()
          .listen((snapshot) async {
        for (final change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final payload = change.doc.data();
            if (payload == null) continue;
            final senderId = payload['sender_id'];
            if (senderId == widget.currentUserId) continue;

            final type = payload['type'];
            if (type == 'end_call') {
              _endCall(reason: 'മറ്റേ വ്യക്തി കോൾ അവസാനിപ്പിച്ചു');
            } else if (type == 'call_rejected') {
              if (mounted) {
                setState(() => _callState = 'rejected');
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('കോൾ നിരസിച്ചു (Call Rejected)'),
                    behavior: SnackBarBehavior.floating,
                    margin: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 20,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    backgroundColor: Colors.red.shade800,
                  ),
                );
                _cleanupAndPop();
              }
            } else if (type == 'call_timeout') {
              if (mounted) {
                setState(() => _callState = 'timeout');
                _cleanupAndPop();
              }
            }
          }
        }
      });
    } catch (e) {
      debugPrint('[SIGNALING] Signaling notice: $e');
    }
  }

  void _toggleMute() async {
    setState(() => _isMuted = !_isMuted);
    if (_agoraEngine != null) {
      await _agoraEngine!.muteLocalAudioStream(_isMuted);
    }
  }

  void _toggleSpeaker() async {
    setState(() => _isSpeakerOn = !_isSpeakerOn);
    if (_agoraEngine != null) {
      await _agoraEngine!.setEnableSpeakerphone(_isSpeakerOn);
    }
  }

  void _toggleCamera() async {
    setState(() => _isCameraOff = !_isCameraOff);
    if (_agoraEngine != null) {
      await _agoraEngine!.muteLocalVideoStream(_isCameraOff);
      if (_isCameraOff) {
        await _agoraEngine!.stopPreview();
      } else {
        await _agoraEngine!.startPreview();
      }
    }
  }

  void _switchCamera() async {
    if (_agoraEngine != null) {
      await _agoraEngine!.switchCamera();
    }
  }

  String get _formattedTime {
    final mins = _remainingSeconds ~/ 60;
    final secs = _remainingSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  Future<void> _endCall({String? reason}) async {
    _ringingTimeoutTimer?.cancel();
    _activeCallTimer?.cancel();
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}

    try {
      _sendSignal({'type': 'end_call', 'sender_id': widget.currentUserId});
    } catch (_) {}

    if (widget.callId != null) {
      try {
        await CallService.instance.updateCallSessionStatus(
          widget.callId!,
          'ended',
          endReason: reason,
        );
      } catch (_) {}
    }

    if (mounted) {
      if (reason != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(reason),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            backgroundColor: Colors.orange.shade800,
          ),
        );
      }
      _cleanupAndPop();
    }
  }

  void _cleanupAndPop() async {
    _ringingTimeoutTimer?.cancel();
    _activeCallTimer?.cancel();
    try {
      VoiceoverPlayer.instance.stop();
    } catch (_) {}

    if (_agoraEngine != null) {
      try {
        await _agoraEngine!.leaveChannel();
        await _agoraEngine!.release();
        _agoraEngine = null;
      } catch (e) {
        debugPrint('[AGORA] Error during call release: $e');
      }
    }

    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  Future<void> _triggerSOS() async {
    if (widget.isAdmin) return;
    HapticFeedback.heavyImpact();
    setState(() => _sosTriggered = true);

    if (widget.callId != null) {
      await CallService.instance.triggerEmergencySOS(
        callId: widget.callId!,
        userId: widget.currentUserId,
      );
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('🚨 അടിയന്തിര SOS അലർട്ട് അഡ്മിനിലേക്ക് അയച്ചു!'),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          backgroundColor: Colors.red.shade800,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  void dispose() {
    try {
      VoiceoverPlayer.instance.stop();
    } catch (_) {}
    _signalingSub?.cancel();
    _holdStatusSubscription?.cancel();
    _holdAudioPlayer.dispose();
    _pulseController.dispose();
    _ringingTimeoutTimer?.cancel();
    _activeCallTimer?.cancel();
    if (_agoraEngine != null) {
      try {
        _agoraEngine!.leaveChannel();
        _agoraEngine!.release();
      } catch (_) {}
    }
    super.dispose();
  }

  void _listenForRemoteHoldStatus() {
    if (widget.callId == null || widget.callId!.isEmpty) return;

    _holdStatusSubscription?.cancel();
    _holdStatusSubscription = FirebaseFirestore.instance
        .collection('call_sessions')
        .doc(widget.callId!)
        .snapshots()
        .listen((doc) async {
      if (doc.exists && doc.data() != null && mounted) {
        final callData = doc.data()!;
        final bool remoteIsOnHold = callData['is_on_hold'] == true;

        if (remoteIsOnHold && !_isOnHold) {
          await _holdAudioPlayer.setReleaseMode(ReleaseMode.loop);
          try {
            await _holdAudioPlayer.play(AssetSource('audio/hold_tune.mp3'));
          } catch (_) {
            await _holdAudioPlayer.play(
              AssetSource('sounds/general_notification.wav'),
            );
          }
        } else if (!remoteIsOnHold && !_isOnHold) {
          await _holdAudioPlayer.stop();
        }
      }
    });
  }

  Future<void> _toggleHold() async {
    final nextHoldState = !_isOnHold;
    setState(() {
      _isOnHold = nextHoldState;
    });

    try {
      if (_agoraEngine != null) {
        await _agoraEngine!.muteLocalAudioStream(nextHoldState);
      }

      if (nextHoldState) {
        await _holdAudioPlayer.setReleaseMode(ReleaseMode.loop);
        try {
          await _holdAudioPlayer.play(AssetSource('audio/hold_tune.mp3'));
        } catch (_) {
          await _holdAudioPlayer.play(
            AssetSource('sounds/general_notification.wav'),
          );
        }
      } else {
        await _holdAudioPlayer.stop();
        if (_agoraEngine != null && !_isMuted) {
          await _agoraEngine!.muteLocalAudioStream(false);
        }
      }

      if (widget.callId != null && widget.callId!.isNotEmpty) {
        try {
          await FirebaseFirestore.instance
              .collection('call_sessions')
              .doc(widget.callId!)
              .update({'is_on_hold': nextHoldState});
        } catch (e) {
          debugPrint('Hold DB update notice: $e');
        }
      }
    } catch (e) {
      debugPrint('Hold toggle error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isRinging = _callState == 'calling';
    final bool isVideo = widget.callType == 'video';

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Column(
          children: [
            // Header Bar
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _localUserJoined
                                ? Icons.shield_outlined
                                : Icons.sync,
                            color: _localUserJoined
                                ? Colors.greenAccent
                                : Colors.amberAccent,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isVideo
                                  ? (_localUserJoined
                                        ? 'സുരക്ഷിത ലൈവ് വീഡിയോ കോൾ'
                                        : 'വീഡിയോ കണക്റ്റ് ചെയ്യുന്നു...')
                                  : (_localUserJoined
                                        ? 'സുരക്ഷിത ലൈവ് ഓഡിയോ കോൾ'
                                        : 'ഓഡിയോ കണക്റ്റ് ചെയ്യുന്നു...'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!isRinging)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _remainingSeconds < 60
                            ? Colors.red.withValues(alpha: 0.2)
                            : Colors.blue.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _remainingSeconds < 60
                              ? Colors.redAccent
                              : Colors.blueAccent,
                        ),
                      ),
                      child: Text(
                        _formattedTime,
                        style: TextStyle(
                          color: _remainingSeconds < 60
                              ? Colors.redAccent
                              : Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.amber, width: 1),
                      ),
                      child: Text(
                        'റിംഗിംഗ്... (${_ringingSeconds}s)',
                        style: const TextStyle(
                          color: Colors.amber,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const Spacer(),

            // Main Display (Agora Video View or Audio Call Avatar)
            if (isVideo && !_isCameraOff)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300, maxHeight: 380),
                child: AspectRatio(
                  aspectRatio: 300 / 380,
                  child: Stack(
                  children: [
                    // Main View (Remote Video if connected, or Local Camera preview while waiting)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.greenAccent,
                            width: 2,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: (_remoteUid != null && _isAgoraInitialized)
                              ? AgoraVideoView(
                                  controller: VideoViewController.remote(
                                    rtcEngine: _agoraEngine!,
                                    canvas: VideoCanvas(
                                      uid: _remoteUid,
                                      renderMode: RenderModeType.renderModeHidden,
                                    ),
                                    connection: RtcConnection(
                                      channelId: _channelName,
                                    ),
                                  ),
                                )
                              : (_isAgoraInitialized
                                  ? Stack(
                                      children: [
                                        Positioned.fill(
                                          child: AgoraVideoView(
                                            controller: VideoViewController(
                                              rtcEngine: _agoraEngine!,
                                              canvas: const VideoCanvas(
                                                uid: 0,
                                                renderMode: RenderModeType
                                                    .renderModeHidden,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          bottom: 12,
                                          left: 12,
                                          right: 12,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black54,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: const Text(
                                              'മറ്റേ വ്യക്തിക്കായി കാത്തിരിക്കുന്നു...',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: Colors.white70,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : const Center(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          CircularProgressIndicator(
                                            color: Colors.greenAccent,
                                          ),
                                          SizedBox(height: 12),
                                          Text(
                                            'ക്യാമറ ആരംഭിക്കുന്നു...',
                                            style: TextStyle(
                                              color: Colors.white70,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )),
                        ),
                      ),
                    ),

                    // Picture-in-Picture (PIP) for Local User when Remote User is visible
                    if (_remoteUid != null && _isAgoraInitialized && !_isCameraOff)
                      Positioned(
                        right: 10,
                        bottom: 10,
                        width: 85,
                        height: 115,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white, width: 1.5),
                            boxShadow: const [
                              BoxShadow(color: Colors.black54, blurRadius: 6),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: AgoraVideoView(
                              controller: VideoViewController(
                                rtcEngine: _agoraEngine!,
                                canvas: const VideoCanvas(
                                  uid: 0,
                                  renderMode: RenderModeType.renderModeHidden,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            )
            else
              ScaleTransition(
                scale: isRinging
                    ? _pulseAnimation
                    : const AlwaysStoppedAnimation(1.0),
                child: CircleAvatar(
                  radius: 64,
                  backgroundColor: isRinging
                      ? Colors.amber.shade800
                      : Colors.deepPurple.shade700,
                  child: Text(
                    widget.targetUserName.isNotEmpty
                        ? widget.targetUserName[0].toUpperCase()
                        : 'U',
                    style: const TextStyle(
                      fontSize: 52,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 20),
            Text(
              widget.targetUserName,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isRinging
                  ? '${widget.targetUserName}-ലേക്ക് കോൾ കണക്റ്റ് ചെയ്യുന്നു...'
                  : (_sosTriggered
                        ? '🚨 അഡ്മിൻ സുരക്ഷാ മോണിറ്ററിംഗ്'
                        : 'അഡ്മിൻ വഴി സുരക്ഷിതമായി കണക്ട് ചെയ്തിരിക്കുന്നു'),
              style: TextStyle(
                fontSize: 13,
                color: isRinging
                    ? Colors.amber
                    : (_sosTriggered ? Colors.redAccent : Colors.white54),
                fontWeight: isRinging ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            const SizedBox(height: 12),
            _buildWelcomeGreetingBadge(),

            const Spacer(),

            // SOS Alert Trigger Button (ONLY for regular users, NOT for Admin)
            if (!widget.isAdmin && !isRinging)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32.0,
                  vertical: 8,
                ),
                child: ElevatedButton.icon(
                  onPressed: _sosTriggered ? null : _triggerSOS,
                  icon: const Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.white,
                  ),
                  label: Text(
                    _sosTriggered
                        ? 'അടിയന്തിര SOS അയച്ചു'
                        : 'അടിയന്തിര SOS (അഡ്മിൻ അലർട്ട്)',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _sosTriggered
                        ? Colors.grey.shade800
                        : Colors.red.shade700,
                    minimumSize: const Duration(seconds: 0) == Duration.zero
                        ? const Size.fromHeight(42)
                        : null,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

            // In-Call Media Controls Bar
            Padding(
              padding: const EdgeInsets.only(bottom: 32.0, top: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Mute Button
                  IconButton.filledTonal(
                    iconSize: 28,
                    onPressed: _toggleMute,
                    icon: Icon(_isMuted ? Icons.mic_off : Icons.mic),
                    style: IconButton.styleFrom(
                      backgroundColor: _isMuted
                          ? Colors.red.shade900
                          : Colors.white24,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(15),
                    ),
                  ),

                  // Hold Button
                  IconButton.filledTonal(
                    iconSize: 28,
                    onPressed: _toggleHold,
                    icon: Icon(
                      _isOnHold
                          ? Icons.pause_circle_filled
                          : Icons.pause_circle_outline,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: _isOnHold
                          ? Colors.amber.shade900
                          : Colors.white24,
                      foregroundColor: _isOnHold ? Colors.amber : Colors.white,
                      padding: const EdgeInsets.all(15),
                    ),
                  ),

                  // Camera Switch Button (Video Call Only)
                  if (isVideo)
                    IconButton.filledTonal(
                      iconSize: 28,
                      onPressed: _switchCamera,
                      icon: const Icon(Icons.flip_camera_ios),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white24,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.all(15),
                      ),
                    ),

                  // Video Camera On/Off Toggle (Video Call Only)
                  if (isVideo)
                    IconButton.filledTonal(
                      iconSize: 28,
                      onPressed: _toggleCamera,
                      icon: Icon(
                        _isCameraOff ? Icons.videocam_off : Icons.videocam,
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: _isCameraOff
                            ? Colors.red.shade900
                            : Colors.white24,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.all(15),
                      ),
                    ),

                  // End Call Button
                  IconButton.filled(
                    iconSize: 34,
                    onPressed: () => _endCall(reason: 'കോൾ അവസാനിപ്പിച്ചു'),
                    icon: const Icon(Icons.call_end),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(18),
                    ),
                  ),

                  // Speakerphone Button
                  IconButton.filledTonal(
                    iconSize: 28,
                    onPressed: _toggleSpeaker,
                    icon: Icon(
                      _isSpeakerOn ? Icons.volume_up : Icons.volume_off,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: _isSpeakerOn
                          ? Colors.blue.shade900
                          : Colors.white24,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(15),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Welcome greeting status chip with interactive audio indicator
  Widget _buildWelcomeGreetingBadge() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _isGreetingPlaying
              ? [const Color(0xFF1E3A8A), const Color(0xFF0F766E)]
              : [const Color(0xFF1E293B), const Color(0xFF0F172A)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _isGreetingPlaying ? Colors.tealAccent : Colors.white24,
          width: 1.2,
        ),
        boxShadow: _isGreetingPlaying
            ? [
                BoxShadow(
                  color: Colors.tealAccent.withValues(alpha: 0.25),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _isGreetingPlaying ? Icons.record_voice_over : Icons.volume_up,
            color: _isGreetingPlaying ? Colors.tealAccent : Colors.white70,
            size: 16,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              _greetingText,
              style: TextStyle(
                color: _isGreetingPlaying ? Colors.tealAccent : Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          if (_isGreetingPlaying)
            const SizedBox(
              width: 10,
              height: 10,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.tealAccent,
              ),
            )
          else
            InkWell(
              onTap: () {
                _hasPlayedGreeting = false;
                _playWelcomeGreeting();
              },
              child: const Tooltip(
                message: 'റീപ്ലേ ചെയ്യുക',
                child: Icon(
                  Icons.replay,
                  color: Colors.white54,
                  size: 15,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
