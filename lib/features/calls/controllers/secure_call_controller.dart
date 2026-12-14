import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../../../core/services/call_privacy_guard_service.dart';
import '../../../core/services/call_service.dart';
import '../sdk/call_sdk_config.dart';
import '../sdk/call_transport.dart';
import '../services/daily_call_limit_service.dart';
import 'secure_call_signaling_bridge.dart';

/// State controller for 1-to-1 calls enforcing Accept-Before-Connect,
/// hidden numbers, Daily 5m cap, and crash-proof auto-mute + disconnect.
class SecureCallController extends ChangeNotifier {
  final String currentUserId;
  final String targetUserId;
  final String targetUserName;
  final String? callId;
  final String callType;
  final bool isCaller;
  final bool isAdmin;
  final bool enableNativeAudio;
  final CallTransport _transport;
  final DailyCallLimitService _limitService;
  final CallPrivacyGuardService _privacyGuard;
  final SecureCallSignalingBridge _bridge = SecureCallSignalingBridge();

  int _remainingSeconds;
  int _ringingSeconds = 30;
  String _callState = 'calling';
  bool _isMuted = false;
  bool _isSpeakerOn = true;
  bool _isCameraOff = false;
  bool _isOnHold = false;
  bool _sosTriggered = false;
  bool _mediaConnected = false;
  bool _isDisposed = false;
  String? _statusNotice;
  String? _privacyAlert;
  Timer? _activeTimer;
  Timer? _ringingTimer;
  void Function(String reason)? onCallClosed;

  SecureCallController({
    required this.currentUserId,
    required this.targetUserId,
    required this.targetUserName,
    required this.callId,
    required this.callType,
    required this.isCaller,
    required this.isAdmin,
    required int maxSeconds,
    this.enableNativeAudio = true,
    CallTransport? transport,
    DailyCallLimitService? limitService,
    CallPrivacyGuardService? privacyGuard,
  })  : _remainingSeconds = maxSeconds.clamp(1, DailyCallLimitService.maxDailySeconds),
        _transport = transport ?? CallTransportFactory.create(CallSdkConfig.fromEnvironment()),
        _limitService = limitService ?? DailyCallLimitService.instance,
        _privacyGuard = privacyGuard ?? CallPrivacyGuardService.instance {
    if (isAdmin && maxSeconds > DailyCallLimitService.maxDailySeconds) {
      _remainingSeconds = maxSeconds;
    }
  }

  String get displayName => CallPrivacyPatterns.redactPhoneFromName(targetUserName);
  String get engineLabel => _transport.engineLabel;
  String get callState => _callState;
  bool get isRinging => _callState == 'calling';
  bool get isConnected => _callState == 'connected';
  bool get isEnded => _callState == 'ended' || _callState == 'rejected' || _callState == 'timeout';
  bool get isMediaConnected => _mediaConnected;
  int get remainingSeconds => _remainingSeconds;
  int get ringingSeconds => _ringingSeconds;
  bool get isMuted => _isMuted;
  bool get isSpeakerOn => _isSpeakerOn;
  bool get isCameraOff => _isCameraOff;
  bool get isOnHold => _isOnHold;
  bool get sosTriggered => _sosTriggered;
  String? get statusNotice => _statusNotice;
  String? get privacyAlert => _privacyAlert;
  Widget? get remoteVideoView => _transport.buildRemoteVideoView(callId ?? 'room');
  Widget? get localVideoPreview => _transport.buildLocalVideoPreview();

  void init({bool attachRemoteSignaling = true}) {
    if (isCaller) {
      _callState = 'calling';
      _startRingingTimeout();
    } else {
      _callState = 'connected';
      _connectMediaAndTimers();
    }
    if (attachRemoteSignaling) {
      _bridge.attach(
        callId: callId,
        currentUserId: currentUserId,
        onRemoteHoldChanged: (hold) {
          _isOnHold = hold;
          _notify();
        },
        onRemoteAccepted: acceptAndConnect,
        onRemoteTerminal: (st, reason) {
          if (isEnded) return;
          _callState = st;
          _closeLocally(reason);
        },
      );
    }
    _notify();
  }

  /// Connects media strictly after the receiver explicitly accepts the call.
  Future<void> acceptAndConnect() async {
    if (_mediaConnected || isEnded || _isDisposed) return;
    _callState = 'connected';
    await _connectMediaAndTimers();
    _notify();
  }

  Future<void> _connectMediaAndTimers() async {
    if (_mediaConnected || isEnded || _isDisposed) return;
    _mediaConnected = true;
    _ringingTimer?.cancel();
    if (enableNativeAudio) CallService.instance.playWelcomePrompt().catchError((_) {});

    await _transport.connect(
      sessionId: callId ?? 'room_${currentUserId}_$targetUserId',
      localUserId: currentUserId,
      isVideo: callType == 'video',
      startMuted: _isMuted,
      startSpeaker: _isSpeakerOn,
      callbacks: CallTransportCallbacks(
        onRemoteLeft: (_) => endCall(reason: 'മറ്റേ വ്യക്തി കോൾ അവസാനിപ്പിച്ചു', notifyRemote: false),
        onStatusMessage: (msg) {
          _statusNotice = msg;
          _notify();
        },
        onTranscript: (text) => _privacyGuard.evaluateTranscript(text),
      ),
    );
    await _privacyGuard.startMonitoring(
      callId: callId ?? 'direct_call',
      onViolation: _handlePrivacyViolation,
    );
    _startActiveTimer();
  }

  void _startRingingTimeout() {
    _ringingTimer?.cancel();
    _ringingSeconds = 30;
    _ringingTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!isRinging || _isDisposed) {
        t.cancel();
        return;
      }
      if (_ringingSeconds <= 1) {
        t.cancel();
        _callState = 'timeout';
        endCall(reason: 'മറുപടി ലഭിച്ചില്ല (Call Timed Out)');
      } else {
        _ringingSeconds--;
        _notify();
      }
    });
  }

  void _startActiveTimer() {
    _activeTimer?.cancel();
    _activeTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!isConnected || _isDisposed) return;
      if (!isAdmin) {
        final rem = await _limitService.recordElapsedSeconds(currentUserId, 1);
        _remainingSeconds = rem < _remainingSeconds ? rem : (_remainingSeconds - 1);
      } else {
        _remainingSeconds--;
      }
      if (_remainingSeconds <= 0) {
        _remainingSeconds = 0;
        await _forceAutoMute();
        await endCall(reason: DailyCallLimitService.limitReachedMessageMl);
      } else {
        _notify();
      }
    });
  }

  Future<void> evaluateTranscript(String text) => _privacyGuard.evaluateTranscript(text);

  Future<void> _handlePrivacyViolation(PrivacyViolation violation) async {
    _privacyAlert = '⚠️ ${violation.reasonMl} (Auto-Muted & Disconnected)';
    await _forceAutoMute();
    await endCall(reason: violation.reasonMl);
  }

  Future<void> _forceAutoMute() async {
    _isMuted = true;
    try {
      await _transport.setMuted(true);
    } catch (_) {}
    _notify();
  }

  Future<void> toggleMute() async {
    if (isRinging) return;
    _isMuted = !_isMuted;
    await _transport.setMuted(_isMuted);
    _notify();
  }

  Future<void> toggleSpeaker() async {
    if (isRinging) return;
    _isSpeakerOn = !_isSpeakerOn;
    await _transport.setSpeaker(_isSpeakerOn);
    _notify();
  }

  Future<void> toggleCamera() async {
    if (isRinging) return;
    _isCameraOff = !_isCameraOff;
    await _transport.setCameraOff(_isCameraOff);
    _notify();
  }

  Future<void> switchCamera() async {
    if (isRinging) return;
    await _transport.switchCamera();
  }

  Future<void> toggleHold() async {
    if (isRinging) return;
    _isOnHold = !_isOnHold;
    await _transport.setMuted(_isOnHold || _isMuted);
    await _bridge.setHoldState(callId, _isOnHold, currentUserId);
    _notify();
  }

  Future<void> triggerSos() async {
    if (_sosTriggered) return;
    _sosTriggered = true;
    await _bridge.sendSos(callId, currentUserId, targetUserId);
    _statusNotice = 'അടിയന്തിര SOS അലർട്ട് അയച്ചു';
    _notify();
  }

  Future<void> endCall({String? reason, bool notifyRemote = true}) async {
    if (isEnded || _isDisposed) return;
    final wasRingingCaller = isCaller && isRinging;
    _callState = _callState == 'timeout' ? 'timeout' : 'ended';
    if (notifyRemote) {
      await _bridge.endRemoteSession(
        callId: callId,
        currentUserId: currentUserId,
        targetUserId: targetUserId,
        wasRingingCaller: wasRingingCaller,
        reason: reason,
      );
    }
    _closeLocally(reason ?? 'കോൾ അവസാനിച്ചു');
  }

  void _closeLocally(String reason) {
    _ringingTimer?.cancel();
    _activeTimer?.cancel();
    _privacyGuard.stopMonitoring();
    _transport.dispose();
    _bridge.dispose();
    _statusNotice = reason;
    _notify();
    final cb = onCallClosed;
    onCallClosed = null;
    if (cb != null) {
      try {
        cb(reason);
      } catch (_) {}
    }
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _ringingTimer?.cancel();
    _activeTimer?.cancel();
    _privacyGuard.stopMonitoring();
    _transport.dispose();
    _bridge.dispose();
    super.dispose();
  }
}
