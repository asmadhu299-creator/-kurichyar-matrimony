import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../models/user_profile.dart';
import '../utils/mock_data.dart';
import 'notification_manager.dart';
import 'notification_recipient_guard.dart';
import 'match_status_security_service.dart';

/// Backend coordination service for user express interests across Firestore and Supabase
class InterestBackendService {
  /// Resolves current logged-in user id with mock fallback
  static String? resolveCurrentUserId() {
    final me = MockData().currentUser;
    String? currentUserId;
    try {
      currentUserId = FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {}
    return currentUserId ?? me?.id;
  }

  /// Calculates human-readable age difference string
  static String getAgeDiffString(UserProfile targetProfile) {
    final me = MockData().currentUser;
    if (me == null) return '';
    final myAge = me.age;
    final targetAge = targetProfile.age;
    final diff = (targetAge - myAge).abs();

    if (diff == 0) {
      return 'ഒരേ വയസ്സ് (Same Age)';
    }

    final String relStr =
        targetAge > myAge ? 'മൂത്തയാൾ (Older)' : 'ഇളയയാൾ (Younger)';
    return '$diff വയസ്സ് വ്യത്യാസം ($diff Years $relStr)';
  }

  /// Plays notification audio chime
  static Future<void> playCelebrationChime() async {
    try {
      final player = AudioPlayer();
      await player
          .play(AssetSource('sounds/general_notification.wav'))
          .catchError((_) {});
    } catch (_) {}
  }

  /// Queries Supabase REST API `user_express_interests` for status
  static Future<
          ({bool found, String? status, String? senderId, String? receiverId})>
      querySupabaseInterest({
    required String currentUserId,
    required String targetId,
  }) async {
    try {
      final supabaseUrl = (dotenv.env['SUPABASE_URL'] ??
              'https://noidreeslytswkmsnmcn.supabase.co')
          .replaceAll(RegExp(r'/+$'), '');
      final anonKey = (dotenv.env['SUPABASE_ANON_KEY'] ?? '').trim();
      if (anonKey.isEmpty) {
        return (found: false, status: null, senderId: null, receiverId: null);
      }

      final headers = {
        'apikey': anonKey,
        'Authorization': 'Bearer $anonKey',
      };

      final url = Uri.parse(
        '$supabaseUrl/rest/v1/user_express_interests?or=(and(sender_id.eq.$currentUserId,receiver_id.eq.$targetId),and(sender_id.eq.$targetId,receiver_id.eq.$currentUserId))&select=*',
      );

      final res = await http.get(url, headers: headers).timeout(
            const Duration(seconds: 3),
          );
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body);
        if (list is List && list.isNotEmpty) {
          for (final item in list) {
            final st = item['status']?.toString().toLowerCase();
            if (st == 'mutual_accepted') {
              return (
                found: true,
                status: 'mutual_accepted',
                senderId: item['sender_id']?.toString(),
                receiverId: item['receiver_id']?.toString(),
              );
            }
          }
          final first = list.first;
          return (
            found: true,
            status: first['status']?.toString().toLowerCase(),
            senderId: first['sender_id']?.toString(),
            receiverId: first['receiver_id']?.toString(),
          );
        }
      }
    } catch (_) {}
    return (found: false, status: null, senderId: null, receiverId: null);
  }

  /// Dual-syncs state changes to Supabase REST API
  static Future<void> syncToSupabase({
    required String senderId,
    required String receiverId,
    required String status,
  }) async {
    try {
      final supabaseUrl = (dotenv.env['SUPABASE_URL'] ??
              'https://noidreeslytswkmsnmcn.supabase.co')
          .replaceAll(RegExp(r'/+$'), '');
      final anonKey = (dotenv.env['SUPABASE_ANON_KEY'] ??
              'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im5vaWRyZWVzbHl0c3drbXNubWNuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODM5NTA2ODksImV4cCI6MjA5OTUyNjY4OX0.VnpX0xjRNi89efECRAzMiu79trSQlblpRjfWZLkjMo4')
          .trim();

      final headers = {
        'apikey': anonKey,
        'Authorization': 'Bearer $anonKey',
        'Content-Type': 'application/json',
        'Prefer': 'resolution=merge-duplicates,return=representation',
      };

      final payload = {
        'sender_id': senderId,
        'receiver_id': receiverId,
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      };

      final url1 = Uri.parse('$supabaseUrl/rest/v1/user_express_interests');
      await http
          .post(url1, headers: headers, body: jsonEncode(payload))
          .timeout(const Duration(seconds: 4))
          .catchError((_) => http.Response('', 500));

      final patchUrl = Uri.parse(
        '$supabaseUrl/rest/v1/user_express_interests?sender_id=eq.$senderId&receiver_id=eq.$receiverId',
      );
      await http
          .patch(
            patchUrl,
            headers: headers,
            body: jsonEncode({
              'status': status,
              'updated_at': DateTime.now().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 4))
          .catchError((_) => http.Response('', 500));

      final url2 = Uri.parse('$supabaseUrl/rest/v1/profile_interests');
      await http
          .post(url2, headers: headers, body: jsonEncode(payload))
          .timeout(const Duration(seconds: 4))
          .catchError((_) => http.Response('', 500));
    } catch (e) {
      debugPrint('[InterestBackendService] Supabase sync notice: $e');
    }
  }

  /// Records mutual acceptance across Firestore collections and Supabase
  static Future<void> recordMutualAcceptance({
    required String currentUserId,
    required String targetId,
  }) async {
    final docId = '${currentUserId}_$targetId';
    final reverseDocId = '${targetId}_$currentUserId';
    final now = FieldValue.serverTimestamp();

    // 1. Dual-update Firestore profile_interests collection
    await FirebaseFirestore.instance
        .collection('profile_interests')
        .doc(reverseDocId)
        .set({
      'status': 'mutual_accepted',
      'accepted_at': now,
      'updated_at': now,
    }, SetOptions(merge: true));

    await FirebaseFirestore.instance
        .collection('profile_interests')
        .doc(docId)
        .set({
      'sender_id': currentUserId,
      'receiver_id': targetId,
      'status': 'mutual_accepted',
      'accepted_at': now,
      'type': 'interest',
      'created_at': now,
      'updated_at': now,
    }, SetOptions(merge: true));

    // 2. Record mutual connection in matches & proposals
    await MatchStatusSecurityService.recordMutualAcceptedInFirestore(
      currentUserId: currentUserId,
      targetProfileId: targetId,
    );

    // 3. Unlock Chat Room
    final roomId = currentUserId.compareTo(targetId) < 0
        ? '${currentUserId}_$targetId'
        : '${targetId}_$currentUserId';
    await FirebaseFirestore.instance.collection('chat_rooms').doc(roomId).set({
      'users': [currentUserId, targetId],
      'is_approved_by_admin': true,
      'is_mutual_accepted': true,
      'updated_at': now,
    }, SetOptions(merge: true)).catchError((_) {});

    // 4. Update local user model
    MockData().currentUser?.agreedMutualMatches.add(targetId);

    // 5. Dual-sync to Supabase
    unawaited(
      syncToSupabase(
        senderId: targetId,
        receiverId: currentUserId,
        status: 'mutual_accepted',
      ),
    );
    unawaited(
      syncToSupabase(
        senderId: currentUserId,
        receiverId: targetId,
        status: 'mutual_accepted',
      ),
    );
  }

  /// Records interest rejection across Firestore and Supabase
  static Future<void> recordRejection({
    required String currentUserId,
    required String targetId,
  }) async {
    final reverseDocId = '${targetId}_$currentUserId';
    final now = FieldValue.serverTimestamp();

    await FirebaseFirestore.instance
        .collection('profile_interests')
        .doc(reverseDocId)
        .set({
      'status': 'rejected',
      'rejected_at': now,
      'updated_at': now,
    }, SetOptions(merge: true));

    unawaited(
      syncToSupabase(
        senderId: targetId,
        receiverId: currentUserId,
        status: 'rejected',
      ),
    );
  }

  /// Dispatches Firestore in-app and FCM push notifications
  static void dispatchNotification({
    required String currentUserId,
    required String targetId,
    required bool isMutual,
  }) {
    unawaited(_dispatchNotificationChecked(
      currentUserId: currentUserId,
      targetId: targetId,
      isMutual: isMutual,
    ));
  }

  static Future<void> _dispatchNotificationChecked({
    required String currentUserId,
    required String targetId,
    required bool isMutual,
  }) async {
    if (await NotificationRecipientGuard.isSelfNotification(
      actorUid: currentUserId,
      recipientUid: targetId,
    )) {
      return;
    }
    final me = MockData().currentUser;
    final myName = me?.name ?? 'ഒരു ഉപയോക്താവ്';

    if (!isMutual) {
      try {
        await FirebaseFirestore.instance.collection('notifications').add({
          'user_id': targetId,
          'sender_id': currentUserId,
          'sender_name': myName,
          'title': '🔔 പുതിയ താല്പര്യം ലഭിച്ചു!',
          'body': '$myName നിങ്ങൾക്ക് താല്പര്യം അറിയിച്ചിട്ടുണ്ട്.',
          'type': 'interest',
          'created_at': FieldValue.serverTimestamp(),
          'is_read': false,
        });
      } catch (e) {
        debugPrint('Firestore interest notification error: $e');
      }

      NotificationManager.instance.sendTargetedTestNotification(
        target: targetId,
        actorUid: currentUserId,
        title: '🔔 $myName നിങ്ങൾക്ക് താല്പര്യം അറിയിച്ചിരിക്കുന്നു!',
        body: '$myName നിങ്ങൾക്ക് താല്പര്യം അറിയിച്ചിട്ടുണ്ട്.',
      );
    } else {
      try {
        await FirebaseFirestore.instance.collection('notifications').add({
          'user_id': targetId,
          'sender_id': currentUserId,
          'sender_name': myName,
          'title': '🎉 പരസ്പര പൊരുത്തം! (Mutual Match)',
          'body':
              '$myName നിങ്ങളുടെ താല്പര്യം സ്വീകരിച്ചു! ചാറ്റും കോളുകളും അൺലോക്ക് ആയി.',
          'type': 'mutual_interest',
          'created_at': FieldValue.serverTimestamp(),
          'is_read': false,
        });
      } catch (_) {}

      NotificationManager.instance.sendTargetedTestNotification(
        target: targetId,
        actorUid: currentUserId,
        title: '🎉 പരസ്പര പൊരുത്തം! (Mutual Match)',
        body:
            '$myName നിങ്ങളുടെ താല്പര്യം സ്വീകരിച്ചു! ചാറ്റും കോളുകളും അൺലോക്ക് ആയി.',
      );
    }
  }
}
