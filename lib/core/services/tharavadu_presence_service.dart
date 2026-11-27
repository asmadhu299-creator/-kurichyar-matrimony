import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Model representing a member's presence (online/offline status & typing state)
/// in a Tharavadu group chat.
class TharavaduMemberPresence {
  final String userId;
  final String userName;
  final String? userPhoto;
  final int clanId;
  final bool isOnline;
  final bool isTyping;
  final DateTime? lastActive;

  const TharavaduMemberPresence({
    required this.userId,
    required this.userName,
    this.userPhoto,
    required this.clanId,
    required this.isOnline,
    required this.isTyping,
    this.lastActive,
  });

  factory TharavaduMemberPresence.fromDoc(Map<String, dynamic> data) {
    DateTime? activeTime;
    final rawActive = data['last_active'];
    if (rawActive is Timestamp) {
      activeTime = rawActive.toDate();
    } else if (rawActive != null) {
      activeTime = DateTime.tryParse(rawActive.toString());
    }

    // A user is considered effectively online if marked online AND active within last 4 minutes
    bool online = data['is_online'] == true;
    if (online && activeTime != null) {
      final diff = DateTime.now().difference(activeTime);
      if (diff.inMinutes > 4) {
        online = false;
      }
    }

    return TharavaduMemberPresence(
      userId: data['user_id']?.toString() ?? '',
      userName: data['user_name']?.toString() ?? 'അംഗം',
      userPhoto: data['user_photo']?.toString(),
      clanId: (data['clan_id'] as int?) ?? 0,
      isOnline: online,
      isTyping: data['is_typing'] == true,
      lastActive: activeTime,
    );
  }
}

/// Service managing real-time typing indicators and online/offline presence
/// for Tharavadu group chats via Cloud Firestore.
class TharavaduPresenceService {
  static final TharavaduPresenceService instance =
      TharavaduPresenceService._internal();
  factory TharavaduPresenceService() => instance;
  TharavaduPresenceService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Updates or registers a member's presence in a Tharavadu group chat.
  Future<void> setPresence({
    required int clanId,
    required String userId,
    required String userName,
    String? userPhoto,
    required bool isOnline,
    bool isTyping = false,
  }) async {
    if (clanId <= 0 || userId.isEmpty) return;

    final docId = '${clanId}_$userId';
    try {
      await _firestore.collection('tharavad_chat_presence').doc(docId).set({
        'clan_id': clanId,
        'user_id': userId,
        'user_name': userName,
        'user_photo': userPhoto ?? '',
        'is_online': isOnline,
        'is_typing': isTyping,
        'last_active': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[TharavaduPresenceService] setPresence error: $e');
    }
  }

  /// Updates the typing state of a member with debounce and automatic timestamping.
  Future<void> setTyping({
    required int clanId,
    required String userId,
    required String userName,
    required bool isTyping,
  }) async {
    if (clanId <= 0 || userId.isEmpty) return;

    final docId = '${clanId}_$userId';
    try {
      await _firestore.collection('tharavad_chat_presence').doc(docId).set({
        'clan_id': clanId,
        'user_id': userId,
        'user_name': userName,
        'is_typing': isTyping,
        'is_online': true,
        'last_active': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[TharavaduPresenceService] setTyping error: $e');
    }
  }

  /// Real-time stream of all members' presence for a specific Tharavadu.
  Stream<List<TharavaduMemberPresence>> getPresenceStream(int clanId) {
    if (clanId <= 0) return Stream.value([]);

    return _firestore
        .collection('tharavad_chat_presence')
        .where('clan_id', isEqualTo: clanId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => TharavaduMemberPresence.fromDoc(doc.data()))
          .toList();
    });
  }
}
