import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../backend/canonical_identity.dart';

/// Sends direct administrative messages safely to Firestore without triggering Kurichiyar AI.
class AdminDirectMessageService {
  AdminDirectMessageService._();
  static final AdminDirectMessageService instance =
      AdminDirectMessageService._();

  static const String channelId = 'kym_ch_admin_messages';

  /// Sends direct admin message to `admin_direct_messages/{canonicalEmailUid}/messages`.
  Future<bool> sendAdminMessage({
    required String targetEmailUid,
    required String messageText,
    String? mediaUrl,
  }) async {
    final cleanUid = CanonicalIdentity.resolveEmailUid(
      email: targetEmailUid,
      fallbackUid: targetEmailUid,
    );
    if (cleanUid.isEmpty || messageText.trim().isEmpty) return false;
    if (Firebase.apps.isEmpty) return false;

    try {
      final db = FirebaseFirestore.instance;
      final msgPayload = {
        'message_text': messageText.trim(),
        'media_url': mediaUrl?.trim() ?? '',
        'sender_role': 'admin',
        'is_admin': true,
        'channel_id': channelId,
        'created_at': FieldValue.serverTimestamp(),
      };

      await db
          .collection('admin_direct_messages')
          .doc(cleanUid)
          .collection('messages')
          .add(msgPayload);

      await db.collection('admin_direct_messages').doc(cleanUid).set({
        'last_message': messageText.trim(),
        'last_updated': FieldValue.serverTimestamp(),
        'target_uid': cleanUid,
        'sender_role': 'admin',
      }, SetOptions(merge: true));

      return true;
    } catch (e) {
      debugPrint('[AdminDirectMessageService] Error sending admin message: $e');
      return false;
    }
  }
}
