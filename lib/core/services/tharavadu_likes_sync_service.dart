import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../features/clan_feed/tharavadu_list.dart';

class TharavaduLikesSyncService {
  /// Aggregates all likes across all posts/messages for a given clan
  /// and automatically updates the global like count in Firestore collections.
  static Future<int> syncClanTotalLikes(int clanId) async {
    if (clanId <= 0) return 0;

    int totalLikes = 0;

    try {
      // 1. Count likes from Firestore `clan_feed_posts`
      try {
        final feedSnap = await FirebaseFirestore.instance
            .collection('clan_feed_posts')
            .where('clan_id', isEqualTo: clanId)
            .get();

        for (final doc in feedSnap.docs) {
          final data = doc.data();
          if (data['reactions'] is Map) {
            totalLikes += (data['reactions'] as Map).length;
          } else if (data['likes'] is List) {
            totalLikes += (data['likes'] as List).length;
          }
        }
      } catch (e) {
        debugPrint('TharavaduLikesSyncService clan_feed_posts query note: $e');
      }

      // 2. Count likes from `taravad_messages`
      try {
        final msgSnap = await FirebaseFirestore.instance
            .collection('taravad_messages')
            .where('clan_id', isEqualTo: clanId.toString())
            .get();

        for (final doc in msgSnap.docs) {
          final data = doc.data();
          if (data['likes'] is List) {
            totalLikes += (data['likes'] as List).length;
          } else if (data['likes_count'] is int) {
            totalLikes += data['likes_count'] as int;
          }
        }
      } catch (e) {
        debugPrint('TharavaduLikesSyncService taravad_messages query note: $e');
      }

      // 3. Count likes from `tharavadu_posts`
      try {
        final postsSnap = await FirebaseFirestore.instance
            .collection('tharavadu_posts')
            .where('clan_id', isEqualTo: clanId)
            .get();

        for (final doc in postsSnap.docs) {
          final data = doc.data();
          totalLikes += (data['likes_count'] as int?) ?? 0;
        }
      } catch (_) {}

      debugPrint(
        'TharavaduLikesSyncService: Total aggregated likes for Clan $clanId = $totalLikes',
      );

      // 4. Update the global like count in Firestore collections
      final updatePayload = {
        'likes_count': totalLikes,
        'total_likes': totalLikes,
      };

      try {
        await FirebaseFirestore.instance
            .collection('tharavadus')
            .doc(clanId.toString())
            .set(updatePayload, SetOptions(merge: true));
      } catch (_) {}

      try {
        await FirebaseFirestore.instance
            .collection('kinship_tharavadu')
            .doc(clanId.toString())
            .set(updatePayload, SetOptions(merge: true));
      } catch (_) {}

      // 5. Update in-memory state in TharavaduService
      final clan = getClanById(clanId);
      if (clan != null) {
        TharavaduService.instance.addOrUpdateClanLocally(clan);
      }

      return totalLikes;
    } catch (e) {
      debugPrint('TharavaduLikesSyncService error: $e');
      return totalLikes;
    }
  }
}
