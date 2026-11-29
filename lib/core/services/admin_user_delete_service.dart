import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'admin_profile_delete_coordinator.dart';

/// Complete user, lead, photo, and cache deletion entry point for Admin actions.
class AdminUserDeleteService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseStorage _storage = FirebaseStorage.instance;

  static Future<bool> deleteUserCompletelyAndPhotos(
    String userId, {
    String? email,
  }) async {
    try {
      final cleanId = userId.trim();
      if (cleanId.isEmpty && (email == null || email.trim().isEmpty)) return false;

      for (final col in const ['posts', 'clan_feed_posts', 'tharavadu_stories']) {
        if (cleanId.isEmpty) continue;
        try {
          final s1 = await _firestore.collection(col).where('userId', isEqualTo: cleanId).get();
          final s2 = await _firestore.collection(col).where('user_id', isEqualTo: cleanId).get();
          for (final doc in {...s1.docs, ...s2.docs}) {
            final d = doc.data();
            final url = d['imageUrl'] ?? d['image_url'] ?? d['media_url'];
            if (url is String && url.startsWith('http')) {
              try { await _storage.refFromURL(url).delete(); } catch (_) {}
            }
            await doc.reference.delete();
          }
        } catch (_) {}
      }

      return await AdminProfileDeleteCoordinator.deleteProfileCompletely(
        userId: cleanId,
        email: email,
      );
    } catch (e) {
      debugPrint('[AdminUserDeleteService] error: $e');
      return false;
    }
  }
}
