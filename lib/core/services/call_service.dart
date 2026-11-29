import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import '../../features/calls/incoming_call_dialog.dart';
import '../utils/mock_data.dart';
import '../widgets/kurichiyar_matrimony_app.dart';
import '../widgets/voiceover_player.dart';
import 'notification_manager.dart';
import 'profile_email_lookup_helper.dart';

/// Centralized In-App Audio & Video Call Service for Mediated Safe Call.
/// Manages WebRTC signaling, `call_sessions` database records, and High-Priority VoIP/Push alerts.
class CallService {
  static final CallService instance = CallService._internal();
  factory CallService() => instance;
  CallService._internal();

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  final AudioPlayer _audioPlayer = AudioPlayer();
  final AudioRecorder _audioRecorder = AudioRecorder();
  String? _currentRecordingPath;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _incomingCallSub;
  String? _activeRingingCallId;

  final List<StreamSubscription> _incomingCallSubs = [];

  /// Global Realtime Listener for Incoming Calls on recipient device
  void listenForIncomingCalls(String userId, [String? email]) {
    if (Firebase.apps.isEmpty) return;
    stopListeningForIncomingCalls();

    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
      email ?? MockData().currentUser?.email ?? FirebaseAuth.instance.currentUser?.email,
    );
    final fbUid = FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
    final targetIds = <String>{
      if (userId.trim().isNotEmpty) userId.trim(),
      if (fbUid.isNotEmpty) fbUid,
      if (cleanEmail.isNotEmpty) cleanEmail,
    };

    void handleSignalData(Map<String, dynamic>? data, String activeKey) {
      if (data == null) return;
      final status = data['status']?.toString().toLowerCase() ?? '';
      final callId = (data['call_id'] ?? data['callId'] ?? '').toString();
      final callerId = (data['caller_id'] ?? data['callerId'] ?? '').toString();
      final callerName = (data['caller_name'] ?? data['callerName'] ?? 'കുറിച്ച്യർ ഉപയോക്താവ്').toString();
      final callType = (data['call_type'] ?? 'audio').toString();
      final isWebRtc = data['is_webrtc'] == true || callType == 'webrtc_voip';

      if (status == 'calling' && callId.isNotEmpty) {
        if (_activeRingingCallId == callId) return;
        _activeRingingCallId = callId;

        try {
          FlutterRingtonePlayer().playRingtone(looping: true);
        } catch (_) {}

        final navContext = appNavigatorKey.currentContext;
        if (navContext != null && navContext.mounted) {
          IncomingCallDialog.show(
            navContext,
            callId: callId,
            callerId: callerId,
            callerName: callerName,
            callType: callType,
            currentUserId: activeKey,
            isWebRtcVoip: isWebRtc,
          );
        }
      } else if (status == 'ended' || status == 'rejected' || status == 'timeout') {
        _activeRingingCallId = null;
        try {
          FlutterRingtonePlayer().stop();
        } catch (_) {}
      }
    }

    for (final docId in targetIds) {
      _incomingCallSubs.add(
        _firestore
            .collection('incoming_call_signals')
            .doc(docId)
            .snapshots()
            .listen((docSnap) {
          if (docSnap.exists && docSnap.data() != null) {
            handleSignalData(docSnap.data(), docId);
          }
        }, onError: (e) {
          debugPrint('[CALL_SERVICE] Incoming call listener notice: $e');
        }),
      );
    }
  }

  void stopListeningForIncomingCalls() {
    for (final sub in _incomingCallSubs) {
      sub.cancel();
    }
    _incomingCallSubs.clear();
    _incomingCallSub?.cancel();
    _incomingCallSub = null;
    _activeRingingCallId = null;
    try {
      FlutterRingtonePlayer().stop();
    } catch (_) {}
  }

  /// 1. Create Call Session in Firestore `call_sessions` collection with status 'calling'
  /// and send high-priority incoming call notification payload to target user.
  Future<String?> initiateCallSession({
    required String callerId,
    required String callerName,
    required String targetUserId,
    required String targetUserName,
    required String callType, // 'audio' or 'video'
    int durationMinutes = 15,
  }) async {
    final String fallbackCallId =
        'call_${DateTime.now().millisecondsSinceEpoch}';
    String callId = fallbackCallId;

    try {
      final docRef = await _firestore.collection('call_sessions').add({
        'caller_id': callerId,
        'caller_name': callerName,
        'receiver_id': targetUserId,
        'target_user_id': targetUserId,
        'target_user_name': targetUserName,
        'call_type': callType,
        'status': 'calling', // 'calling' -> 'connected' -> 'ended' / 'rejected' / 'timeout'
        'created_at': FieldValue.serverTimestamp(),
        'duration_minutes': durationMinutes,
      });
      callId = docRef.id;

      // 2. Broadcast High-Priority Realtime VoIP / Incoming Call Payload Signal via Firestore room
      try {
        await _firestore.collection('call_rooms').doc(callId).set({
          'call_id': callId,
          'caller_id': callerId,
          'caller_name': callerName,
          'target_user_id': targetUserId,
          'target_user_name': targetUserName,
          'call_type': callType,
          'channel_name': callId,
          'status': 'calling',
          'priority': 'high',
          'duration_minutes': durationMinutes,
          'created_at': FieldValue.serverTimestamp(),
        });
      } catch (rtErr) {
        debugPrint('[CALL_SERVICE] Realtime signal notice: $rtErr');
      }

      // 3. Broadcast to incoming_call_signals across target UID & normalized Email ID
      try {
        final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(targetUserId);
        final targetDocIds = <String>{
          if (targetUserId.trim().isNotEmpty) targetUserId.trim(),
          if (cleanEmail.isNotEmpty) cleanEmail,
        };

        for (final docId in targetDocIds) {
          try {
            await _firestore.collection('incoming_call_signals').doc(docId).set({
              'call_id': callId,
              'caller_id': callerId,
              'caller_name': callerName,
              'target_user_id': targetUserId,
              'target_user_email': cleanEmail,
              'target_user_name': targetUserName,
              'call_type': callType,
              'channel_name': callId,
              'status': 'calling',
              'priority': 'high',
              'duration_minutes': durationMinutes,
              'timestamp': FieldValue.serverTimestamp(),
            });
          } catch (_) {}
        }
        debugPrint('[CALL_SERVICE] Successfully broadcasted incoming_call_signals for $targetDocIds');
      } catch (sigErr) {
        debugPrint('[CALL_SERVICE] Error writing incoming_call_signals: $sigErr');
      }

      // 4. Queue In-App Notification Record in Firestore Notifications
      try {
        await _firestore.collection('notifications').add({
          'user_id': targetUserId,
          'type': 'incoming_call',
          'title': callType == 'video'
              ? '📹 ഇൻകമിംഗ് വീഡിയോ കോൾ'
              : '📞 ഇൻകമിംഗ് ഓഡിയോ കോൾ',
          'body': '$callerName നിങ്ങളെ $callType കോൾ ചെയ്യുന്നു...',
          'data': {
            'call_id': callId,
            'caller_id': callerId,
            'caller_name': callerName,
            'call_type': callType,
            'channel_name': callId,
            'status': 'calling',
            'priority': 'high',
          },
          'created_at': FieldValue.serverTimestamp(),
        });
      } catch (notifErr) {
        debugPrint('[CALL_SERVICE] Notification insert notice: $notifErr');
      }

      // 5. Lookup recipient FCM Token and Dispatch High-Priority Push Notification
      try {
        final recipientToken =
            await NotificationManager.instance.getUserFcmToken(targetUserId);
        if (recipientToken != null && recipientToken.isNotEmpty) {
          debugPrint(
            '[CALL_SERVICE] Found recipient token ($recipientToken). Sending high-priority FCM push...',
          );
          await NotificationManager.instance.sendPush(
            tokens: [recipientToken],
            title: callType == 'video'
                ? '📹 ഇൻകമിംഗ് വീഡിയോ കോൾ'
                : '📞 ഇൻകമിംഗ് ഓഡിയോ കോൾ',
            body: '$callerName നിങ്ങളെ വിളിക്കുന്നു...',
            data: {
              'type': 'INCOMING_CALL',
              'call_id': callId,
              'caller_id': callerId,
              'caller_name': callerName,
              'target_user_id': targetUserId,
              'target_user_name': targetUserName,
              'call_type': callType,
              'channel_name': callId,
              'status': 'calling',
              'priority': 'high',
              'click_action': 'FLUTTER_NOTIFICATION_CLICK',
            },
          );
          debugPrint('[CALL_SERVICE] FCM push sent successfully.');
        } else {
          debugPrint(
            '[CALL_SERVICE] Notice: Recipient $targetUserId has no registered FCM token.',
          );
        }
      } catch (fcmErr) {
        debugPrint('[CALL_SERVICE] FCM Push send error: $fcmErr');
      }

      return callId;
    } catch (e) {
      debugPrint('[CALL_SERVICE] Error initiating call session: $e');
      return fallbackCallId;
    }
  }

  /// Update call session status in `call_sessions` and `call_requests` collections
  Future<void> updateCallSessionStatus(
    String callId,
    String status, {
    String? endReason,
    String? targetUserId,
  }) async {
    final updateData = <String, dynamic>{
      'status': status,
      if (status == 'ended' || status == 'rejected' || status == 'timeout')
        'ended_at': FieldValue.serverTimestamp(),
    };
    if (endReason != null) {
      updateData['end_reason'] = endReason;
    }

    for (final col in [
      'call_sessions',
      'call_requests',
      'webrtc_calls',
      'direct_calls',
      'calls',
    ]) {
      try {
        await _firestore.collection(col).doc(callId).set(updateData, SetOptions(merge: true));
      } catch (_) {}
    }

    try {
      final roomData = <String, dynamic>{'status': status};
      if (endReason != null) roomData['end_reason'] = endReason;
      await _firestore.collection('call_rooms').doc(callId).set(roomData, SetOptions(merge: true));
    } catch (_) {}

    // Update incoming_call_signals across UID and normalized email to dismiss ringing everywhere
    try {
      String? tId = targetUserId;
      if (tId == null || tId.isEmpty) {
        final roomSnap = await _firestore.collection('call_rooms').doc(callId).get();
        tId = roomSnap.data()?['target_user_id']?.toString();
      }
      final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
        MockData().currentUser?.email ?? FirebaseAuth.instance.currentUser?.email,
      );
      final signalTargets = <String>{
        if (tId != null && tId.trim().isNotEmpty) tId.trim(),
        if (cleanEmail.isNotEmpty) cleanEmail,
      };
      final signalData = <String, dynamic>{
        'status': status,
        'call_id': callId,
        'updated_at': FieldValue.serverTimestamp(),
        if (endReason != null) 'end_reason': endReason,
      };
      for (final docId in signalTargets) {
        await _firestore.collection('incoming_call_signals').doc(docId).set(signalData, SetOptions(merge: true));
      }
    } catch (_) {}

    try {
      await FlutterCallkitIncoming.endCall(callId);
    } catch (_) {}

    try {
      FlutterRingtonePlayer().stop();
    } catch (_) {}
  }

  /// Handle Call Rejection
  Future<void> rejectCallSession(String callId, String targetUserId) async {
    await updateCallSessionStatus(
      callId,
      'rejected',
      endReason: 'User Rejected Call',
      targetUserId: targetUserId,
    );
  }

  /// Handle 30-Second Ringing Timeout
  Future<void> timeoutCallSession(String callId, String targetUserId) async {
    await updateCallSessionStatus(
      callId,
      'timeout',
      endReason: '30s Ringing Timeout',
      targetUserId: targetUserId,
    );
  }

  /// Plays the Malayalam Welcome Prompt for In-App Audio & Video calls
  Future<void> playWelcomePrompt() async {
    try {
      final chimePlayer = AudioPlayer();
      try {
        await chimePlayer.play(AssetSource('audio/in_app_chime.wav'));
      } catch (_) {}
      await VoiceoverPlayer.instance.init();
      await VoiceoverPlayer.instance.speak('കുറിച്ചർ മാട്രിമോണിയിലേക്ക് സ്വാഗതം');
    } catch (e) {
      debugPrint('[CALL_SERVICE] Error playing welcome prompt: $e');
    }
  }

  /// Helper for sending raw call request
  Future<String?> sendCallRequest({
    required String callerId,
    required String receiverId,
  }) async {
    try {
      final ref = await _firestore.collection('call_requests').add({
        'caller_id': callerId,
        'receiver_id': receiverId,
        'status': 'pending_user_b',
        'created_at': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } catch (e) {
      debugPrint('Error sending call request: $e');
      return null;
    }
  }

  Future<void> acceptCallByUserB(String requestId) async {
    try {
      await _firestore
          .collection('call_requests')
          .doc(requestId)
          .update({'status': 'b_accepted_pending_admin'});
    } catch (e) {
      debugPrint('Error accepting call by user B: $e');
    }
  }

  Future<void> declineCallByUserB(String requestId) async {
    try {
      await _firestore
          .collection('call_requests')
          .doc(requestId)
          .update({'status': 'rejected_by_b'});
    } catch (e) {
      debugPrint('Error declining call by user B: $e');
    }
  }

  Future<void> approveCallByAdmin(String requestId) async {
    try {
      await _firestore
          .collection('call_requests')
          .doc(requestId)
          .update({
            'status': 'admin_approved',
            'approved_at': FieldValue.serverTimestamp(),
          });
    } catch (e) {
      debugPrint('Error approving call by admin: $e');
    }
  }

  Future<void> rejectOrEndCall(String requestId) async {
    await updateCallSessionStatus(
      requestId,
      'ended',
      endReason: 'Call Terminated',
    );
  }

  Future<void> triggerEmergencySOS({
    required String callId,
    required String userId,
  }) async {
    try {
      await updateCallSessionStatus(callId, 'sos_triggered');
      await _firestore.collection('call_sos_alerts').add({
        'call_id': callId,
        'triggered_by': userId,
        'created_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Error triggering emergency SOS: $e');
    }
  }

  Future<String?> initiateAdminCall({
    required String adminId,
    required String targetUserId,
    required String targetUserName,
    required String callType,
    int durationMinutes = 15,
  }) async {
    return initiateCallSession(
      callerId: adminId,
      callerName: 'Admin Support',
      targetUserId: targetUserId,
      targetUserName: targetUserName,
      callType: callType,
      durationMinutes: durationMinutes,
    );
  }

  // ── Agent Client Call & Recording Methods ──

  // 1. ക്ലയന്റ് ഏജന്റിനെ വിളിക്കുമ്പോൾ
  Future<String?> initiateCall({
    required String clientId,
    required String clientPinCode,
  }) async {
    // a. വെൽക്കം മെസ്സേജ് പ്ലേ ചെയ്യുന്നു
    try {
      await _audioPlayer.play(AssetSource('audio/welcome.mp3'));
    } catch (_) {}

    // b. ആ പിൻകോഡിലുള്ള, നിലവിൽ ഫ്രീയായ ഏജന്റിനെ തിരയുന്നു
    QuerySnapshot agentSnapshot = await _firestore
        .collection('agents')
        .where('is_online', isEqualTo: true)
        .where('is_busy', isEqualTo: false)
        .where('target_pincodes', arrayContains: clientPinCode)
        .orderBy('last_call_at', descending: false)
        .limit(1)
        .get();

    if (agentSnapshot.docs.isEmpty) {
      return null; // നിലവിൽ ആ പിൻകോഡിൽ ഏജന്റുമാർ ഫ്രീ അല്ല
    }

    String agentId = agentSnapshot.docs.first.id;

    // c. ഫയർസ്റ്റോറിൽ കോൾ ഉണ്ടാക്കുന്നു (നമ്പറുകൾ മാസ്ക് ചെയ്തിരിക്കും)
    DocumentReference callRef = await _firestore.collection('calls').add({
      'client_id': clientId,
      'agent_id': agentId,
      'status': 'RINGING',
      'created_at': FieldValue.serverTimestamp(),
      'recording_url': '',
      'call_notes': '',
    });

    // ഏജന്റിനെ busy ആക്കുന്നു
    await _firestore.collection('agents').doc(agentId).update({'is_busy': true});

    return callRef.id;
  }

  // 2. ഏജന്റ് കോൾ എടുക്കുമ്പോൾ റെക്കോർഡിംഗ് ആരംഭിക്കുന്നു
  Future<void> startCallRecording(String callId) async {
    if (await _audioRecorder.hasPermission()) {
      final Directory tempDir = await getTemporaryDirectory();
      _currentRecordingPath = '${tempDir.path}/call_$callId.m4a';

      await _audioRecorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: _currentRecordingPath!,
      );

      await _firestore.collection('calls').doc(callId).update({
        'status': 'IN_PROGRESS',
      });
    }
  }

  // 3. കോൾ അവസാനിക്കുമ്പോൾ സേവ് ചെയ്ത് Firebase-ലേക്ക് അപ്ലോഡ് ചെയ്യുന്നു
  Future<void> endCallAndUploadRecording({
    required String callId,
    required String agentId,
    String? callNotes,
  }) async {
    final path = await _audioRecorder.stop();

    String downloadUrl = '';
    if (path != null) {
      File audioFile = File(path);
      // Firebase Storage-ലേക്ക് അപ്ലോഡ് ചെയ്യുന്നു
      UploadTask uploadTask = FirebaseStorage.instance
          .ref('call_recordings/$callId.m4a')
          .putFile(audioFile);

      TaskSnapshot snapshot = await uploadTask;
      downloadUrl = await snapshot.ref.getDownloadURL();
    }

    // ഫയർസ്റ്റോറിൽ അപ്ഡേറ്റ് ചെയ്യുന്നു (അഡ്മിന് കേൾക്കാൻ ലിങ്ക് റെഡി)
    await _firestore.collection('calls').doc(callId).update({
      'status': 'ENDED',
      'recording_url': downloadUrl,
      'call_notes': callNotes ?? '',
      'ended_at': FieldValue.serverTimestamp(),
    });

    // ഏജന്റിനെ വീണ്ടും free ആക്കുന്നു
    await _firestore.collection('agents').doc(agentId).update({
      'is_busy': false,
      'last_call_at': FieldValue.serverTimestamp(),
    });
  }

  /// Launch native phone dialer with phone number sanitization
  static Future<void> launchPhoneCall(BuildContext context, String phoneNumber) =>
      makePhoneCall(context, phoneNumber);
}

/// Helper function to launch native phone dialer with phone number sanitization
Future<void> makePhoneCall(BuildContext context, String phoneNumber) async {
  // നമ്പറിലെ സ്പേസുകളും അനാവശ്യ ചിഹ്നങ്ങളും ഒഴിവാക്കുന്നു
  final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
  final Uri launchUri = Uri(
    scheme: 'tel',
    path: cleanNumber,
  );

  try {
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ഫോൺ ഡയലർ തുറക്കാൻ കഴിഞ്ഞില്ല.')),
        );
      }
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('കോൾ ചെയ്യുന്നതിൽ തടസ്സം: $e')),
      );
    }
  }
}
