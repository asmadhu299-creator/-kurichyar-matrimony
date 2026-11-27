import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../utils/mock_data.dart';
import 'local_cache_service.dart';

class ProfileDeletionService {
  static final ProfileDeletionService instance = ProfileDeletionService._();
  ProfileDeletionService._();

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseStorage get _storage => FirebaseStorage.instance;

  /// Permanently removes the user profile across all collections,
  /// deletes orphaned references, clears local cache, and records
  /// the ID in the persistent tombstone blacklist to prevent auto-sync resurrection.
  Future<void> deleteProfilePermanently(
    String userId, {
    String? phone,
    String? email,
  }) async {
    debugPrint('[ProfileDeletionService] INITIATING PERMANENT PURGE FOR: $userId');

    // 1. Immediate local cache and memory eviction
    try {
      await LocalCacheService.instance.markProfileDeleted(userId);
      await LocalCacheService.instance.purgeProfileFromCache(userId);
      MockData().removeProfile(userId);
      if (MockData().currentUser?.id == userId) {
        MockData().logout();
      }
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    } catch (e) {
      debugPrint('[ProfileDeletionService] Local memory eviction warning: $e');
    }

    // 2. Cascade delete from all Firestore profile collections
    try {
      final batch = _firestore.batch();
      batch.delete(_firestore.collection('kurichiyar_profiles').doc(userId));
      batch.delete(_firestore.collection('users').doc(userId));
      batch.delete(_firestore.collection('profiles').doc(userId));
      await batch.commit();
      debugPrint('[ProfileDeletionService] Purged primary profile documents.');
    } catch (e) {
      debugPrint('[ProfileDeletionService] Error deleting primary profile docs: $e');
    }

    // 3. Cascade delete associated documents and references

    // A. Registration Leads
    try {
      final leadDocs = await _firestore
          .collection('registration_leads')
          .where('phone', isEqualTo: phone ?? '')
          .get();
      for (final doc in leadDocs.docs) {
        await doc.reference.delete();
      }
      final leadDocById = await _firestore
          .collection('registration_leads')
          .doc(userId)
          .get();
      if (leadDocById.exists) {
        await leadDocById.reference.delete();
      }
    } catch (e) {
      debugPrint('[ProfileDeletionService] Error cleaning registration leads: $e');
    }

    // B. Matches & Interactions
    try {
      final senderMatches = await _firestore
          .collection('matches')
          .where('sender_id', isEqualTo: userId)
          .get();
      for (final doc in senderMatches.docs) {
        await doc.reference.delete();
      }
      final receiverMatches = await _firestore
          .collection('matches')
          .where('receiver_id', isEqualTo: userId)
          .get();
      for (final doc in receiverMatches.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      debugPrint('[ProfileDeletionService] Error cleaning matches: $e');
    }

    // C. Notifications
    try {
      final notifs = await _firestore
          .collection('notifications')
          .where('recipient_id', isEqualTo: userId)
          .get();
      for (final doc in notifs.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      debugPrint('[ProfileDeletionService] Error cleaning notifications: $e');
    }

    // D. User stories and statuses
    try {
      final collections = [
        'statuses',
        'stories',
        'tharavad_stories',
        'tharavadu_statuses',
      ];
      for (final col in collections) {
        final docs1 = await _firestore
            .collection(col)
            .where('user_id', isEqualTo: userId)
            .get();
        for (final doc in docs1.docs) {
          await doc.reference.delete();
        }
        final docs2 = await _firestore
            .collection(col)
            .where('creator_id', isEqualTo: userId)
            .get();
        for (final doc in docs2.docs) {
          await doc.reference.delete();
        }
      }
    } catch (e) {
      debugPrint('[ProfileDeletionService] Error cleaning stories/statuses: $e');
    }

    // E. Clan Feed Posts & Likes
    try {
      final feedPosts = await _firestore
          .collection('clan_feed_posts')
          .where('user_id', isEqualTo: userId)
          .get();
      for (final doc in feedPosts.docs) {
        await doc.reference.delete();
      }
      final likes = await _firestore
          .collection('post_likes')
          .where('user_id', isEqualTo: userId)
          .get();
      for (final doc in likes.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      debugPrint('[ProfileDeletionService] Error cleaning clan posts/likes: $e');
    }

    // F. Family Change Requests & Tree nodes
    try {
      final requests = await _firestore
          .collection('family_change_requests')
          .where('user_id', isEqualTo: userId)
          .get();
      for (final doc in requests.docs) {
        await doc.reference.delete();
      }
      final members = await _firestore
          .collection('family_members')
          .where('user_id', isEqualTo: userId)
          .get();
      for (final doc in members.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      debugPrint('[ProfileDeletionService] Error cleaning family tree records: $e');
    }

    // 4. Firebase Storage Cleanup
    try {
      final profilePhotosRef = _storage.ref().child('profile_photos').child(userId);
      final listResult = await profilePhotosRef.listAll();
      for (final item in listResult.items) {
        await item.delete();
      }
    } catch (e) {
      debugPrint('[ProfileDeletionService] Storage cleanup note: $e');
    }

    // 5. Firebase Auth Account Deletion (if current user)
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null && currentUser.uid == userId) {
      try {
        await currentUser.delete();
        debugPrint('[ProfileDeletionService] Deleted Firebase Auth account.');
      } catch (authErr) {
        debugPrint('[ProfileDeletionService] Firebase Auth deletion requires recent login: $authErr');
        await FirebaseAuth.instance.signOut();
      }
    }

    // Trigger UI refresh
    MockData().notifyDataChanged();
    debugPrint('[ProfileDeletionService] COMPLETE PURGE FINISHED FOR: $userId');
  }
}
