import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Shared WebRTC STUN/TURN config and Firestore answer/candidate writers.
class WebRtcIceHelper {
  static const List<String> collections = ['webrtc_calls', 'direct_calls', 'call_requests'];

  static Map<String, dynamic> get configuration => {
        'iceServers': [
          {'urls': 'stun:stun.l.google.com:19302'},
          {'urls': 'stun:stun1.l.google.com:19302'},
          {'urls': 'stun:stun.cloudflare.com:3478'},
          {
            'urls': ['turn:openrelay.metered.ca:80', 'turn:openrelay.metered.ca:443'],
            'username': 'openrelayproject',
            'credential': 'openrelayproject',
          },
        ],
      };

  static Map<String, dynamic> buildAnswerPayload(String sdp) => {
        'answer': {'type': 'answer', 'sdp': sdp},
        'status': 'accepted',
        'updated_at': FieldValue.serverTimestamp(),
      };

  static Future<void> publishAnswer(FirebaseFirestore firestore, String callId, String sdp) async {
    final batch = firestore.batch();
    final payload = buildAnswerPayload(sdp);
    for (final col in [...collections, 'calls', 'call_sessions', 'call_rooms']) {
      batch.set(firestore.collection(col).doc(callId), payload, SetOptions(merge: true));
    }
    await batch.commit();
  }

  static void writeCalleeCandidate(FirebaseFirestore firestore, String callId, RTCIceCandidate c) {
    final map = {'candidate': c.candidate, 'sdpMid': c.sdpMid ?? '0', 'sdpMLineIndex': c.sdpMLineIndex ?? 0};
    for (final col in collections) {
      final ref = firestore.collection(col).doc(callId);
      ref.collection('calleeCandidates').add(map);
      ref.set({'callee_candidates': FieldValue.arrayUnion([map])}, SetOptions(merge: true));
    }
  }
}
