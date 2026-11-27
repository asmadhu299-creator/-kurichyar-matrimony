import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';

class TharavadPhotoService {
  /// Scans all feed photos for a specific clan, calculates the highest likes,
  /// and updates the Tharavad's main image dynamically.
  static Future<void> updateTharavadMainPhoto(int clanId) async {
    try {
      // 1. Fetch all posts for this clan that have an image
      final snap = await FirebaseFirestore.instance
          .collection('clan_feed_posts')
          .where('clan_id', isEqualTo: clanId)
          .where('is_profile_photo', isEqualTo: true)
          .get();

      if (snap.docs.isEmpty) {
        return; // No photos exist for this Tharavad
      }

      // 2. Parse posts to identify the one with the highest number of likes
      String? winningPhotoUrl;
      int maxLikes = -1;

      for (var doc in snap.docs) {
        try {
          final data = doc.data();
          data['id'] = doc.id;
          final post = StatusPost.fromMap(data);

          // Ensure it's a photo post and has a valid URL
          final photoUrl = post.feedPhotoUrl ?? data['media_url']?.toString();
          if (photoUrl != null && photoUrl.isNotEmpty) {
            final likeCount = post.likes.length;

            if (likeCount > maxLikes) {
              maxLikes = likeCount;
              winningPhotoUrl = photoUrl;
            }
          }
        } catch (e) {
          debugPrint('Error parsing StatusPost in photo selection: $e');
        }
      }

      // 3. Update the tharavadus / kinship_tharavadu collections with the winning photo
      if (winningPhotoUrl != null) {
        await FirebaseFirestore.instance
            .collection('tharavadus')
            .doc(clanId.toString())
            .set({'image_url': winningPhotoUrl}, SetOptions(merge: true));

        await FirebaseFirestore.instance
            .collection('kinship_tharavadu')
            .doc(clanId.toString())
            .set({'image_url': winningPhotoUrl}, SetOptions(merge: true));

        debugPrint(
          'Tharavad $clanId main photo updated to: $winningPhotoUrl (Likes: $maxLikes)',
        );
      }
    } catch (e) {
      debugPrint('Error in updateTharavadMainPhoto: $e');
    }
  }
}
