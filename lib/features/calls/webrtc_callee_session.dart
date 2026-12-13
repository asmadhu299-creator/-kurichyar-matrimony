import 'package:flutter/foundation.dart';
// Temporarily disabled while flutter_webrtc is removed from pubspec.yaml.
// import 'dart:async';
// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:flutter_webrtc/flutter_webrtc.dart';
// import 'webrtc_ice_helper.dart';

/// Handles Firestore-backed WebRTC audio answer flow for Admin-initiated calls.
/// Temporarily stubbed while flutter_webrtc is removed from pubspec.yaml.
class WebRtcCalleeSession {
  bool _isMuted = false;

  bool get isMuted => _isMuted;
  Object? get remoteStream => null;

  Future<bool> acceptCall({required String callId, required void Function(String) onStateChange}) async {
    debugPrint('[WebRtcCalleeSession] WebRTC temporarily disabled for $callId');
    return false;
  }

  void toggleMute() {
    _isMuted = !_isMuted;
  }

  Future<void> dispose() async {}
}
