import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import '../../features/calls/incoming_call_dialog.dart';
import '../utils/mock_data.dart';
import '../widgets/kurichiyar_matrimony_app.dart';
import 'call_privacy_patterns.dart';
import 'call_signal_guard.dart';
import 'profile_email_lookup_helper.dart';

/// Handles Firestore incoming call subscriptions, timestamp validation, and stale cleanup.
class IncomingCallListenerHelper {
  static const List<String> collections = [
    'incoming_call_signals', 'direct_calls', 'call_sessions',
    'call_requests', 'active_support_calls', 'webrtc_calls', 'calls',
  ];

  final List<StreamSubscription> _subs = [];
  String? _activeRingingCallId;
  Timer? _activeExpiryTimer;

  Future<void> start(FirebaseFirestore firestore, String userId, [String? email]) async {
    stop();
    await CallSignalGuard.instance.loadPersistedHandledIds();
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
      email ?? MockData().currentUser?.email ?? FirebaseAuth.instance.currentUser?.email,
    );
    final uid = userId.trim().isNotEmpty ? userId.trim() : (FirebaseAuth.instance.currentUser?.uid.trim() ?? '');
    final targetIds = <String>{if (uid.isNotEmpty) uid, if (cleanEmail.isNotEmpty) cleanEmail};

    void listenQ(Query<Map<String, dynamic>> q, String col, String key) => _subs.add(q.snapshots().listen((qs) {
      for (final doc in qs.docs) {
        final d = Map<String, dynamic>.from(doc.data());
        d['call_id'] = d['call_id'] ?? d['callId'] ?? doc.id;
        _handleSignal(firestore, d, key, col: col, docId: doc.id, hasPending: doc.metadata.hasPendingWrites);
      }
    }, onError: (_) {}));

    for (final col in collections) {
      for (final docId in targetIds) {
        _subs.add(firestore.collection(col).doc(docId).snapshots().listen((s) {
          if (!s.exists || s.data() == null) return;
          final d = Map<String, dynamic>.from(s.data()!);
          d['call_id'] = d['call_id'] ?? d['callId'] ?? s.id;
          _handleSignal(firestore, d, docId, col: col, docId: s.id, hasPending: s.metadata.hasPendingWrites);
        }, onError: (_) {}));
      }
      if (cleanEmail.isNotEmpty) {
        for (final f in const ['email', 'target_user_email', 'receiver_email']) { listenQ(firestore.collection(col).where(f, isEqualTo: cleanEmail), col, cleanEmail); }
      }
      if (uid.isNotEmpty && col != 'incoming_call_signals') {
        for (final f in const ['target_user_id', 'receiver_id']) { listenQ(firestore.collection(col).where(f, isEqualTo: uid), col, uid); }
      }
    }
  }

  void _handleSignal(FirebaseFirestore firestore, Map<String, dynamic> data, String activeKey,
      {required String col, required String docId, required bool hasPending}) {
    final callId = (data['call_id'] ?? data['callId'] ?? '').toString().trim();
    if (callId.isEmpty) return;
    final status = (data['status'] ?? '').toString().toLowerCase().trim();
    if (CallSignalGuard.isTerminalStatus(status) || data['ended_at'] != null || data['endedAt'] != null) {
      dismissActiveCall(callId);
      return;
    }
    if (CallSignalGuard.instance.isHandled(callId) || !CallSignalGuard.isRingingStatus(status)) return;
    if (!CallSignalGuard.isCallFresh(data, allowMissingTimestamp: hasPending)) {
      debugPrint('[CALL_SERVICE] Expiring stale call $callId ($col/$docId)');
      dismissActiveCall(callId);
      firestore.collection(col).doc(docId).set(
        {'status': 'missed', 'call_id': callId, 'updated_at': FieldValue.serverTimestamp()}, SetOptions(merge: true),
      ).catchError((_) {});
      return;
    }
    if (_activeRingingCallId == callId) return;
    _activeRingingCallId = callId;
    final remaining = CallSignalGuard.remainingActiveSeconds(data).clamp(5, 45);
    _activeExpiryTimer?.cancel();
    _activeExpiryTimer = Timer(Duration(seconds: remaining), () => dismissActiveCall(callId));
    try { FlutterRingtonePlayer().playRingtone(looping: true); } catch (_) {}
    final navContext = appNavigatorKey.currentContext;
    if (navContext == null || !navContext.mounted) return;
    final callType = (data['call_type'] ?? 'audio').toString();
    IncomingCallDialog.show(
      navContext, callId: callId, callerId: (data['caller_id'] ?? data['callerId'] ?? '').toString(),
      callerName: CallPrivacyPatterns.redactPhoneFromName(
        (data['caller_name'] ?? data['callerName'] ?? 'അഡ്മിൻ സപ്പോർട്ട്').toString(),
      ),
      callType: callType, currentUserId: activeKey,
      isWebRtcVoip: data['is_webrtc'] == true || callType == 'webrtc_voip', autoDismissSeconds: remaining,
    );
  }

  void dismissActiveCall(String callId) {
    CallSignalGuard.instance.markHandled(callId);
    if (_activeRingingCallId == callId) { _activeRingingCallId = null; _activeExpiryTimer?.cancel(); try { FlutterRingtonePlayer().stop(); } catch (_) {} }
    IncomingCallDialog.dismissIfActive(callId);
    try { FlutterCallkitIncoming.endCall(callId); } catch (_) {}
  }

  void stop() {
    _activeExpiryTimer?.cancel(); _activeExpiryTimer = null;
    for (final s in _subs) { s.cancel(); } _subs.clear();
    _activeRingingCallId = null;
    try { FlutterRingtonePlayer().stop(); } catch (_) {}
  }
}
