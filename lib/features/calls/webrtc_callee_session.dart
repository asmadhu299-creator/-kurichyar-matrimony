import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'webrtc_ice_helper.dart';

/// Handles Firestore-backed WebRTC audio answer flow for Admin-initiated calls.
class WebRtcCalleeSession {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final List<StreamSubscription> _subs = [];
  final Set<String> _addedCandidates = {};
  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  bool _remoteSet = false;
  bool _isMuted = false;

  bool get isMuted => _isMuted;
  MediaStream? get remoteStream => _remoteStream;

  Future<bool> acceptCall({required String callId, required void Function(String) onStateChange}) async {
    try {
      _localStream = await navigator.mediaDevices.getUserMedia({'audio': true, 'video': false});
      _pc = await createPeerConnection(WebRtcIceHelper.configuration);

      for (final track in _localStream!.getTracks()) {
        await _pc!.addTrack(track, _localStream!);
      }

      _pc!.onTrack = (RTCTrackEvent event) {
        debugPrint('[WebRtcCalleeSession] onTrack event: ${event.track.kind}, id: ${event.track.id}');
        if (event.track.kind == 'audio') {
          event.track.enabled = true;
          if (event.streams.isNotEmpty) {
            _remoteStream = event.streams.first;
            for (final t in _remoteStream!.getAudioTracks()) {
              t.enabled = true;
            }
          }
        }
      };

      _pc!.onAddStream = (MediaStream stream) {
        debugPrint('[WebRtcCalleeSession] onAddStream event: ${stream.id}');
        _remoteStream = stream;
        for (final t in _remoteStream!.getAudioTracks()) {
          t.enabled = true;
        }
      };

      _pc!.onIceCandidate = (c) {
        if ((c.candidate ?? '').isNotEmpty) WebRtcIceHelper.writeCalleeCandidate(_firestore, callId, c);
      };

      _pc!.onConnectionState = (s) {
        if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          if (!kIsWeb) {
            try { Helper.setSpeakerphoneOn(true); } catch (_) {}
          }
          onStateChange('connected');
        }
        if (s == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
            s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          onStateChange('ended');
        }
      };

      _listenSignaling(callId, onStateChange);
      for (final col in WebRtcIceHelper.collections) {
        final snap = await _firestore.collection(col).doc(callId).get();
        if (await _handleDocData(callId, snap.data(), onStateChange)) break;
      }
      return true;
    } catch (e) {
      debugPrint('[WebRtcCalleeSession] accept error: $e');
      return false;
    }
  }

  void _listenSignaling(String callId, void Function(String) onState) {
    for (final col in WebRtcIceHelper.collections) {
      final ref = _firestore.collection(col).doc(callId);
      _subs.add(ref.snapshots().listen((snap) => _handleDocData(callId, snap.data(), onState)));
      _subs.add(ref.collection('callerCandidates').snapshots().listen((qs) {
        for (final doc in qs.docs) { _addCandidate('${col}_${doc.id}', doc.data()); }
      }));
    }
  }

  Future<bool> _handleDocData(String callId, Map<String, dynamic>? data, void Function(String) onState) async {
    if (data == null || _pc == null) return false;
    final status = (data['status'] ?? '').toString().toLowerCase();
    if (status == 'ended' || status == 'cancelled' || status == 'rejected') { onState('ended'); return false; }
    final cands = data['caller_candidates'] ?? data['callerCandidates'];
    if (cands is List) {
      for (int i = 0; i < cands.length; i++) {
        if (cands[i] is Map) _addCandidate('root_$i', Map<String, dynamic>.from(cands[i]));
      }
    }
    if (_remoteSet) return true;
    final offer = data['offer'];
    if (offer is Map && (offer['sdp'] ?? '').toString().isNotEmpty) {
      _remoteSet = true;
      await _pc!.setRemoteDescription(RTCSessionDescription(offer['sdp'].toString(), (offer['type'] ?? 'offer').toString()));
      final ans = await _pc!.createAnswer();
      await _pc!.setLocalDescription(ans);
      await WebRtcIceHelper.publishAnswer(_firestore, callId, ans.sdp ?? '');
      if (!kIsWeb) {
        try { await Helper.setSpeakerphoneOn(true); } catch (_) {}
      }
      onState('connected');
      return true;
    }
    return false;
  }

  Future<void> _addCandidate(String key, Map<String, dynamic> map) async {
    if (_pc == null || _addedCandidates.contains(key)) return;
    final str = (map['candidate'] ?? '').toString();
    if (str.isEmpty) return;
    _addedCandidates.add(key);
    try { await _pc!.addCandidate(RTCIceCandidate(str, map['sdpMid']?.toString() ?? '0', (map['sdpMLineIndex'] as num?)?.toInt() ?? 0)); } catch (_) {}
  }

  void toggleMute() {
    _isMuted = !_isMuted;
    for (final t in _localStream?.getAudioTracks() ?? const <MediaStreamTrack>[]) { t.enabled = !_isMuted; }
  }

  Future<void> dispose() async {
    for (final s in _subs) { await s.cancel(); }
    _subs.clear();
    _localStream?.getTracks().forEach((t) => t.stop());
    await _localStream?.dispose();
    await _pc?.close();
    _pc = null;
  }
}
