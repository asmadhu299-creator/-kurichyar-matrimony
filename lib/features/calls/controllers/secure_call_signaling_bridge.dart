import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/call_service.dart';

/// Firestore listener & signaling bridge for [SecureCallController].
class SecureCallSignalingBridge {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _holdSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _signalsSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sessionSub;

  void attach({
    required String? callId,
    required String currentUserId,
    required void Function(bool onHold) onRemoteHoldChanged,
    required VoidCallback onRemoteAccepted,
    required void Function(String state, String reason) onRemoteTerminal,
  }) {
    final cleanId = callId?.trim() ?? '';
    if (cleanId.isEmpty || Firebase.apps.isEmpty) return;

    try {
      final db = FirebaseFirestore.instance;
      _holdSub?.cancel();
      _holdSub = db.collection('call_rooms').doc(cleanId).snapshots().listen((snap) {
        final data = snap.data();
        if (data == null) return;
        final isHold = data['is_on_hold'] == true;
        final by = data['hold_by']?.toString();
        onRemoteHoldChanged(isHold && by != currentUserId);
      }, onError: (_) {});

      _sessionSub?.cancel();
      _sessionSub = db.collection('call_sessions').doc(cleanId).snapshots().listen((snap) {
        final data = snap.data();
        if (data == null) return;
        final st = (data['status'] ?? '').toString().toLowerCase().trim();
        if (st == 'accepted' || st == 'connected' || st == 'in_progress') {
          onRemoteAccepted();
        } else if (st == 'rejected' || st == 'declined') {
          onRemoteTerminal('rejected', 'കോൾ നിരസിച്ചു (Call Rejected)');
        } else if (st == 'timeout' || st == 'missed') {
          onRemoteTerminal('timeout', 'മറുപടി ലഭിച്ചില്ല (Call Timed Out)');
        } else if (st == 'cancelled' || st == 'ended') {
          onRemoteTerminal('ended', 'മറ്റേ വ്യക്തി കോൾ അവസാനിപ്പിച്ചു');
        }
      }, onError: (_) {});

      _signalsSub?.cancel();
      _signalsSub = db.collection('call_rooms').doc(cleanId).collection('signals').snapshots().listen((qs) {
        for (final change in qs.docChanges) {
          if (change.type != DocumentChangeType.added) continue;
          final payload = change.doc.data();
          if (payload == null || payload['sender_id'] == currentUserId) continue;
          final type = payload['type']?.toString();
          if (type == 'call_accepted') {
            onRemoteAccepted();
          } else if (type == 'call_rejected') {
            onRemoteTerminal('rejected', 'കോൾ നിരസിച്ചു (Call Rejected)');
          } else if (type == 'call_timeout') {
            onRemoteTerminal('timeout', 'മറുപടി ലഭിച്ചില്ല (Call Timed Out)');
          } else if (type == 'end_call') {
            onRemoteTerminal('ended', 'മറ്റേ വ്യക്തി കോൾ അവസാനിപ്പിച്ചു');
          }
        }
      }, onError: (_) {});
    } catch (e) {
      debugPrint('[SecureCallSignalingBridge] Attach fallback: $e');
    }
  }

  Future<void> setHoldState(String? callId, bool hold, String userId) async {
    final cleanId = callId?.trim() ?? '';
    if (cleanId.isEmpty || Firebase.apps.isEmpty) return;
    try {
      await FirebaseFirestore.instance.collection('call_rooms').doc(cleanId).set(
        {'is_on_hold': hold, 'hold_by': hold ? userId : null},
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  Future<void> sendSos(String? callId, String userId, String targetUserId) async {
    final cleanId = callId?.trim() ?? '';
    if (Firebase.apps.isEmpty) return;
    try {
      await FirebaseFirestore.instance.collection('call_sos_alerts').add({
        'call_id': cleanId,
        'reporter_id': userId,
        'reported_user_id': targetUserId,
        'timestamp': FieldValue.serverTimestamp(),
        'status': 'urgent_review',
      });
    } catch (_) {}
  }

  Future<void> endRemoteSession({
    required String? callId,
    required String currentUserId,
    required String targetUserId,
    required bool wasRingingCaller,
    required String? reason,
  }) async {
    final cleanId = callId?.trim() ?? '';
    if (cleanId.isEmpty || Firebase.apps.isEmpty) return;
    try {
      if (wasRingingCaller) {
        await CallService.instance.cancelCallSession(cleanId, currentUserId, targetUserId);
      } else {
        await CallService.instance.updateCallSessionStatus(
          cleanId, 'ended', endReason: reason ?? 'Call Ended', targetUserId: targetUserId,
        );
      }
    } catch (_) {}
  }

  void dispose() {
    _holdSub?.cancel();
    _signalsSub?.cancel();
    _sessionSub?.cancel();
  }
}
