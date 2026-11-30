import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import '../../features/calls/incoming_call_dialog.dart';
import 'call_signal_guard.dart';

/// Validates FCM call notifications against timestamp age and Firestore call state.
class FcmCallGuardHelper {
  static const Set<String> _callPushTypes = {
    'CALL',
    'INCOMING_CALL',
    'INCOMING_WEBRTC_CALL',
    'AUDIO_CALL',
    'VIDEO_CALL',
  };

  static bool isIncomingCallPush(Map<String, dynamic> data) =>
      _callPushTypes.contains((data['type'] ?? '').toString().toUpperCase());

  static Future<bool> shouldDisplayPushCall(
    RemoteMessage message, {
    FirebaseFirestore? firestore,
  }) async {
    final data = Map<String, dynamic>.from(message.data);
    final callId = (data['call_id'] ?? data['callId'] ?? data['id'] ?? '').toString().trim();
    if (callId.isEmpty) return false;

    await CallSignalGuard.instance.loadPersistedHandledIds();
    final pushStatus = (data['status'] ?? '').toString().toLowerCase().trim();
    if (CallSignalGuard.isTerminalStatus(pushStatus)) {
      await _dismiss(callId);
      return false;
    }
    if (CallSignalGuard.instance.isHandled(callId)) return false;

    final now = DateTime.now();
    final dataFresh = CallSignalGuard.isCallFresh(data, now: now, allowMissingTimestamp: true);
    final hasDataTs = CallSignalGuard.extractSignalTimestamp(data) != null;
    if (!dataFresh) {
      await _dismiss(callId);
      return false;
    }
    if (!hasDataTs && message.sentTime != null) {
      final ageSec = now.difference(message.sentTime!).inSeconds.abs();
      if (ageSec > CallSignalGuard.maxActiveCallAgeSeconds) {
        await _dismiss(callId);
        return false;
      }
    }

    if (firestore != null) {
      for (final col in const ['direct_calls', 'webrtc_calls', 'calls']) {
        try {
          final snap = await firestore.collection(col).doc(callId).get();
          if (!snap.exists || snap.data() == null) continue;
          final docData = Map<String, dynamic>.from(snap.data()!);
          final docStatus = (docData['status'] ?? '').toString().toLowerCase().trim();
          if (CallSignalGuard.isTerminalStatus(docStatus) ||
              !CallSignalGuard.isCallFresh(docData, now: now, allowMissingTimestamp: true)) {
            await _dismiss(callId);
            return false;
          }
        } catch (_) {}
      }
    }
    return true;
  }

  static Future<void> _dismiss(String callId) async {
    await CallSignalGuard.instance.markHandled(callId);
    IncomingCallDialog.dismissIfActive(callId);
    try { await FlutterCallkitIncoming.endCall(callId); } catch (_) {}
  }
}
