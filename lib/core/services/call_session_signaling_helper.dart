import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'call_privacy_patterns.dart';
import 'call_signal_guard.dart';
import 'incoming_call_listener_helper.dart';

/// Helper for privacy-safe 1-to-1 session ID generation and strict accept-before-connect signaling.
class CallSessionSignalingHelper {
  CallSessionSignalingHelper._();

  static const Set<String> _closedBeforeAccept = {
    'ended', 'cancelled', 'rejected', 'declined', 'timeout', 'missed', 'expired',
  };

  /// Deterministic, phone-free session room key derived solely from user IDs + call ID.
  static String buildGeneratedRoomId(String callerId, String targetUserId, String callId) {
    final pair = [callerId.trim(), targetUserId.trim()]..sort();
    final digest = base64Url.encode(utf8.encode('${pair[0]}:${pair[1]}')).replaceAll('=', '');
    final shortPair = digest.length > 10 ? digest.substring(0, 10) : digest;
    final cleanCall = callId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return 'km_${shortPair}_$cleanCall';
  }

  /// Strips phone numbers from participant names before storing or transmitting signaling docs.
  static Map<String, dynamic> buildInitialSessionPayload({
    required String callerId,
    required String callerName,
    required String targetUserId,
    required String targetUserName,
    required String callType,
    required int durationMinutes,
    required int maxDurationSeconds,
    required bool paidAccessVerified,
  }) {
    return {
      'caller_id': callerId.trim(),
      'caller_name': CallPrivacyPatterns.redactPhoneFromName(callerName),
      'receiver_id': targetUserId.trim(),
      'target_user_id': targetUserId.trim(),
      'target_user_name': CallPrivacyPatterns.redactPhoneFromName(targetUserName),
      'call_type': callType,
      'status': 'ringing',
      'priority': 'high',
      'hide_phone_numbers': true,
      'paid_access_verified': paidAccessVerified,
      'duration_minutes': durationMinutes,
      'max_duration_seconds': maxDurationSeconds,
      'created_at': FieldValue.serverTimestamp(),
    };
  }

  /// Receiver explicitly accepts a ringing call. Returns false if call was already cancelled/timed out.
  static Future<bool> acceptCallSession({
    required FirebaseFirestore firestore,
    required IncomingCallListenerHelper incomingHelper,
    required String callId,
    required String acceptedBy,
  }) async {
    final cleanId = callId.trim();
    if (cleanId.isEmpty) return false;
    incomingHelper.dismissActiveCall(cleanId);
    await CallSignalGuard.instance.markHandled(cleanId);
    try { FlutterRingtonePlayer().stop(); } catch (_) {}
    try { await FlutterCallkitIncoming.endCall(cleanId); } catch (_) {}

    try {
      final sessionSnap = await firestore.collection('call_sessions').doc(cleanId).get();
      final existingStatus = (sessionSnap.data()?['status'] ?? '').toString().toLowerCase().trim();
      if (_closedBeforeAccept.contains(existingStatus) || sessionSnap.data()?['ended_at'] != null) {
        return false;
      }
      final payload = <String, dynamic>{
        'status': 'accepted',
        'accepted_by': acceptedBy.trim(),
        'accepted_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      };
      await firestore.collection('call_sessions').doc(cleanId).set(payload, SetOptions(merge: true));
      await firestore.collection('call_rooms').doc(cleanId).set(payload, SetOptions(merge: true));
      await firestore.collection('call_rooms').doc(cleanId).collection('signals').add({
        'type': 'call_accepted',
        'sender_id': acceptedBy.trim(),
        'timestamp': FieldValue.serverTimestamp(),
      });
      if (acceptedBy.trim().isNotEmpty) {
        await firestore.collection('incoming_call_signals').doc(acceptedBy.trim()).set({
          'status': 'accepted', 'call_id': cleanId, 'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      return true;
    } catch (e) {
      debugPrint('[CALL_SIGNAL] acceptCallSession error: $e');
      return false;
    }
  }

  /// Sends a typed signal into `call_rooms/{callId}/signals` safely.
  static Future<void> sendRoomSignal(
    FirebaseFirestore firestore,
    String callId,
    String type,
    String senderId,
  ) async {
    if (callId.trim().isEmpty) return;
    try {
      await firestore.collection('call_rooms').doc(callId).collection('signals').add({
        'type': type, 'sender_id': senderId, 'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }
}
