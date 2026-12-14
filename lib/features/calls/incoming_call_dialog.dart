import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import '../../core/services/call_privacy_patterns.dart';
import '../../core/services/call_service.dart';
import '../../core/services/call_signal_guard.dart';
import '../../core/utils/haptic_helper.dart';
import 'incoming_call_dialog_ui.dart';
import 'services/call_accept_navigation_helper.dart';
import 'webrtc_incoming_call_screen.dart';

/// High-priority incoming call dialog with immediate remote dismissal and replay protection.
class IncomingCallDialog extends StatefulWidget {
  final String callId, callerId, callerName, callType, currentUserId;
  final bool isWebRtcVoip;
  final int autoDismissSeconds;
  static bool isShowing = false;
  static String? _activeCallId;
  static BuildContext? _activeDialogContext;

  const IncomingCallDialog({
    super.key, required this.callId, required this.callerId, required this.callerName,
    required this.callType, required this.currentUserId, this.isWebRtcVoip = false, this.autoDismissSeconds = 30,
  });

  static Future<void> show(
    BuildContext context, {
    required String callId, required String callerId, required String callerName,
    required String callType, required String currentUserId,
    bool isWebRtcVoip = false, int autoDismissSeconds = 30,
  }) async {
    if (isShowing || CallSignalGuard.instance.isHandled(callId)) return;
    isShowing = true; _activeCallId = callId;
    try {
      await showDialog(
        context: context, barrierDismissible: false,
        builder: (_) => IncomingCallDialog(
          callId: callId, callerId: callerId, callerName: callerName, callType: callType,
          currentUserId: currentUserId, isWebRtcVoip: isWebRtcVoip, autoDismissSeconds: autoDismissSeconds,
        ),
      );
    } finally {
      isShowing = false;
      if (_activeCallId == callId) { _activeCallId = null; _activeDialogContext = null; }
    }
  }

  static void dismissIfActive(String callId) {
    if (_activeCallId != callId) return;
    _stopAudio(callId);
    final ctx = _activeDialogContext; _activeDialogContext = null; _activeCallId = null;
    WidgetsBinding.instance.addPostFrameCallback((_) { if (ctx != null && ctx.mounted && Navigator.canPop(ctx)) Navigator.pop(ctx); });
  }

  static void _stopAudio(String callId) {
    try { FlutterRingtonePlayer().stop(); } catch (_) {}
    try { FlutterCallkitIncoming.endCall(callId); } catch (_) {}
  }

  @override
  State<IncomingCallDialog> createState() => _IncomingCallDialogState();
}

class _IncomingCallDialogState extends State<IncomingCallDialog> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  Timer? _autoDismissTimer;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    IncomingCallDialog._activeDialogContext = context;
    if (CallSignalGuard.instance.isHandled(widget.callId)) { WidgetsBinding.instance.addPostFrameCallback((_) => _closeLocally()); return; }
    HapticHelper.heavyImpact();
    try { FlutterRingtonePlayer().playRingtone(looping: true); } catch (_) {}
    _autoDismissTimer = Timer(Duration(seconds: widget.autoDismissSeconds), () {
      if (_dismissed) return;
      CallService.instance.updateCallSessionStatus(widget.callId, 'missed', endReason: 'No Answer Timeout', targetUserId: widget.currentUserId);
      _closeLocally();
    });
  }

  void _silenceAndMark() {
    if (_dismissed) return;
    _dismissed = true; _autoDismissTimer?.cancel();
    CallSignalGuard.instance.markHandled(widget.callId);
    IncomingCallDialog._stopAudio(widget.callId);
  }

  void _closeLocally() { _silenceAndMark(); if (mounted && Navigator.canPop(context)) Navigator.pop(context); }

  Future<void> _acceptCall() async {
    _silenceAndMark();
    final nav = Navigator.of(context);
    if (nav.canPop()) nav.pop();
    if (widget.isWebRtcVoip || widget.callType == 'webrtc_voip') {
      nav.push(MaterialPageRoute(
        builder: (_) => WebRtcIncomingCallScreen(
          callId: widget.callId,
          callerName: CallPrivacyPatterns.redactPhoneFromName(widget.callerName),
          currentUserId: widget.currentUserId,
        ),
      ));
      return;
    }
    await CallAcceptNavigationHelper.acceptAndOpenCall(
      navigator: nav,
      callId: widget.callId,
      callerId: widget.callerId,
      callerName: widget.callerName,
      callType: widget.callType,
      currentUserId: widget.currentUserId,
    );
  }

  Future<void> _rejectCall() async {
    _silenceAndMark();
    await CallService.instance.rejectCallSession(widget.callId, widget.currentUserId);
    if (mounted && Navigator.canPop(context)) Navigator.pop(context);
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    if (IncomingCallDialog._activeDialogContext == context) IncomingCallDialog._activeDialogContext = null;
    IncomingCallDialog._stopAudio(widget.callId); _pulse.dispose(); super.dispose();
  }

  @override
  Widget build(BuildContext context) => IncomingCallDialogBody(
    pulseController: _pulse,
    isVideo: widget.callType == 'video',
    callerName: CallPrivacyPatterns.redactPhoneFromName(widget.callerName),
    onAccept: _acceptCall,
    onReject: _rejectCall,
  );
}
