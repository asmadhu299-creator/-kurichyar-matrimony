import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../core/services/call_service.dart';
import '../../core/services/call_signal_guard.dart';
import '../../core/services/profile_email_lookup_helper.dart';
import '../../core/services/support_unread_service.dart';
import '../../core/utils/mock_data.dart';
import '../calls/incoming_call_dialog.dart';
import '../notifications/admin_realtime_alert_helper.dart';
import 'verification_legacy_call_dialog.dart';

/// Global listener for incoming Admin/verification calls with strict age + handled guards.
class VerificationCallListener extends StatefulWidget {
  final Widget child;
  const VerificationCallListener({super.key, required this.child});
  @override
  State<VerificationCallListener> createState() => _VerificationCallListenerState();
}

class _VerificationCallListenerState extends State<VerificationCallListener> {
  final List<StreamSubscription> _callSubscriptions = [];
  StreamSubscription? _authSubscription;
  bool _isShowingDialog = false;
  String? _activeListeningUid;
  String? _activeListeningEmail;

  @override
  void initState() {
    super.initState();
    try {
      _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
        (user) => user != null ? _startListeners(user.uid, user.email) : _stopListeners(),
      );
      final current = FirebaseAuth.instance.currentUser;
      final mock = MockData().currentUser;
      if (current != null || mock != null) _startListeners(current?.uid ?? mock?.id ?? '', current?.email ?? mock?.email);
    } catch (_) {}
  }

  Future<void> _startListeners(String uid, String? email) async {
    if (Firebase.apps.isEmpty) return;
    final cleanUid = uid.trim();
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(email ?? MockData().currentUser?.email);
    if (cleanUid.isEmpty && cleanEmail.isEmpty) return;
    if (_activeListeningUid == cleanUid &&
        _activeListeningEmail == cleanEmail &&
        _callSubscriptions.isNotEmpty) {
      return;
    }
    _activeListeningUid = cleanUid;
    _activeListeningEmail = cleanEmail;
    await CallSignalGuard.instance.loadPersistedHandledIds();
    CallService.instance.listenForIncomingCalls(cleanUid, cleanEmail);
    SupportUnreadService.instance.init(cleanUid, cleanEmail);
    AdminRealtimeAlertHelper.instance.startListening();
    _stopCalls();
    final col = FirebaseFirestore.instance.collection('calls');
    if (cleanUid.isNotEmpty) {
      _callSubscriptions.add(
        col.where('target_user_id', isEqualTo: cleanUid).snapshots().listen(
              _onCallsSnapshot,
              onError: (_) {},
            ),
      );
    }
    if (cleanEmail.isNotEmpty) {
      _callSubscriptions.add(
        col.where('receiver_email', isEqualTo: cleanEmail).snapshots().listen(
              _onCallsSnapshot,
              onError: (_) {},
            ),
      );
    }
  }

  void _onCallsSnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
    if (!mounted || snapshot.docs.isEmpty) return;
    for (final doc in snapshot.docs) {
      final data = Map<String, dynamic>.from(doc.data());
      final status = (data['status'] ?? '').toString().toLowerCase().trim();
      if (CallSignalGuard.isTerminalStatus(status) || data['ended_at'] != null) {
        CallSignalGuard.instance.markHandled(doc.id);
        IncomingCallDialog.dismissIfActive(doc.id);
        continue;
      }
      if (!CallSignalGuard.isRingingStatus(status) || CallSignalGuard.instance.isHandled(doc.id)) continue;
      if (!CallSignalGuard.isCallFresh(data, allowMissingTimestamp: doc.metadata.hasPendingWrites)) {
        CallSignalGuard.instance.markHandled(doc.id);
        IncomingCallDialog.dismissIfActive(doc.id);
        FirebaseFirestore.instance.collection('calls').doc(doc.id).set(
          {'status': 'missed', 'updated_at': FieldValue.serverTimestamp()}, SetOptions(merge: true),
        ).catchError((_) {});
        continue;
      }
      final callType = (data['call_type'] ?? '').toString();
      if (callType == 'webrtc_voip' || data['is_webrtc'] == true) {
        IncomingCallDialog.show(
          context, callId: doc.id,
          callerId: (data['caller_id'] ?? data['agent_id'] ?? 'ADMIN').toString(),
          callerName: (data['caller_name'] ?? 'അഡ്മിൻ സപ്പോർട്ട്').toString(),
          callType: callType, currentUserId: FirebaseAuth.instance.currentUser?.uid ?? '',
          isWebRtcVoip: true, autoDismissSeconds: CallSignalGuard.remainingActiveSeconds(data).clamp(5, 45),
        );
        return;
      }
      if (_isShowingDialog) return;
      _isShowingDialog = true;
      showLegacyVerificationCallDialog(
        context: context, callDocId: doc.id, roomName: (data['channel_name'] ?? doc.id).toString(),
        onDismissed: () { CallSignalGuard.instance.markHandled(doc.id); _isShowingDialog = false; },
      );
      return;
    }
  }

  void _stopCalls() { for (final s in _callSubscriptions) { s.cancel(); } _callSubscriptions.clear(); }
  void _stopListeners() {
    _activeListeningUid = null;
    _activeListeningEmail = null;
    _stopCalls();
    AdminRealtimeAlertHelper.instance.stopListening();
  }

  @override
  void dispose() { _authSubscription?.cancel(); _stopListeners(); super.dispose(); }
  @override
  Widget build(BuildContext context) => widget.child;
}
