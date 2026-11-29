import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../core/services/call_service.dart';
import '../../core/services/profile_email_lookup_helper.dart';
import '../../core/services/support_unread_service.dart';
import '../../core/utils/mock_data.dart';
import '../calls/incoming_call_dialog.dart';
import '../notifications/admin_realtime_alert_helper.dart';
import 'verification_legacy_call_dialog.dart';

/// Global listener for incoming Admin/verification calls and real-time admin alerts.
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

  @override
  void initState() {
    super.initState();
    try {
      _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
        (user) => user != null ? _startListeners(user.uid, user.email) : _stopListeners(),
      );
      final current = FirebaseAuth.instance.currentUser;
      final mock = MockData().currentUser;
      if (current != null || mock != null) {
        _startListeners(current?.uid ?? mock?.id ?? '', current?.email ?? mock?.email);
      }
    } catch (_) {}
  }

  void _startListeners(String uid, String? email) {
    if (Firebase.apps.isEmpty) return;
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(email ?? MockData().currentUser?.email);
    if (uid.trim().isEmpty && cleanEmail.isEmpty) return;
    CallService.instance.listenForIncomingCalls(uid, cleanEmail);
    SupportUnreadService.instance.init(uid, cleanEmail);
    AdminRealtimeAlertHelper.instance.startListening();
    _stopCalls();
    final col = FirebaseFirestore.instance.collection('calls');
    if (uid.trim().isNotEmpty) {
      _callSubscriptions.add(col.where('target_user_id', isEqualTo: uid.trim()).where('status', isEqualTo: 'calling').limit(1).snapshots().listen(_onCallsSnapshot));
    }
    if (cleanEmail.isNotEmpty) {
      _callSubscriptions.add(col.where('receiver_email', isEqualTo: cleanEmail).where('status', isEqualTo: 'calling').limit(1).snapshots().listen(_onCallsSnapshot));
    }
  }

  void _onCallsSnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
    if (!mounted || snapshot.docs.isEmpty) return;
    final doc = snapshot.docs.first;
    final data = doc.data();
    final callType = (data['call_type'] ?? '').toString();
    if (callType == 'webrtc_voip' || data['is_webrtc'] == true) {
      IncomingCallDialog.show(
        context,
        callId: doc.id,
        callerId: (data['caller_id'] ?? data['agent_id'] ?? 'ADMIN').toString(),
        callerName: (data['caller_name'] ?? 'അഡ്മിൻ സപ്പോർട്ട്').toString(),
        callType: callType,
        currentUserId: FirebaseAuth.instance.currentUser?.uid ?? '',
        isWebRtcVoip: true,
      );
      return;
    }
    if (_isShowingDialog) return;
    _isShowingDialog = true;
    showLegacyVerificationCallDialog(
      context: context, callDocId: doc.id, roomName: (data['channel_name'] ?? doc.id).toString(), onDismissed: () => _isShowingDialog = false,
    );
  }

  void _stopCalls() {
    for (final s in _callSubscriptions) { s.cancel(); }
    _callSubscriptions.clear();
  }

  void _stopListeners() {
    _stopCalls();
    AdminRealtimeAlertHelper.instance.stopListening();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _stopListeners();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
