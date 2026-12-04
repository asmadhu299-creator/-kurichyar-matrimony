import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/local_cache_service.dart';
import '../../../core/services/profile_approval_filter_helper.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../../core/utils/photo_helper.dart';

/// Fetches approved profiles with normalized public HTTPS photo URLs for Guest/Public Hub.
class GuestProfilesFetcher {
  static void normalizePhotoFields(Map<String, dynamic> data) {
    final resolved = getSafePhotoUrl(data);
    final httpsUrl = resolved.startsWith('https://')
        ? resolved
        : (resolved.isNotEmpty ? resolveGsUrl(resolved) : '');
    if (httpsUrl.startsWith('https://')) {
      for (final k in const [
        'photo_url', 'photoUrl', 'imageUrl', 'image_url',
        'profile_photo', 'profilePhoto', 'profile_photo_url', 'profilePhotoUrl',
      ]) {
        data[k] = httpsUrl;
      }
    }
    final bytes = getSafePhotoBytes(data);
    if (bytes != null && bytes.isNotEmpty) {
      data['imageBytes'] = bytes;
      data['image_bytes'] = bytes;
    }
  }

  static Future<List<Map<String, dynamic>>> fetchApprovedMaps({
    bool refresh = false,
    int limit = 40,
  }) async {
    if (Firebase.apps.isEmpty) return [];
    final db = FirebaseFirestore.instance;
    final seenIds = <String>{};
    final deletedIds = LocalCacheService.instance.getDeletedProfileIds();
    final results = <Map<String, dynamic>>[];

    for (final col in ['kurichiyar_profiles', 'users', 'profiles']) {
      try {
        QuerySnapshot<Map<String, dynamic>>? snap;
        if (!refresh) {
          try {
            snap = await db
                .collection(col)
                .limit(limit)
                .get(const GetOptions(source: Source.cache))
                .timeout(const Duration(seconds: 1));
          } catch (_) {}
        }

        if (snap == null || snap.docs.isEmpty) {
          try {
            snap = await db
                .collection(col)
                .limit(limit)
                .get(const GetOptions(source: Source.server))
                .timeout(const Duration(seconds: 2));
          } catch (_) {
            try {
              snap = await db
                  .collection(col)
                  .limit(limit)
                  .get(const GetOptions(source: Source.cache));
            } catch (_) {}
          }
        }

        if (snap != null) {
          for (final doc in snap.docs) {
            if (!seenIds.add(doc.id) || deletedIds.contains(doc.id)) continue;
            final data = Map<String, dynamic>.from(doc.data());
            data['id'] = data['id'] ?? doc.id;
            if (ProfileEmailLookupHelper.isDeletedMap(data)) continue;
            if (!ProfileApprovalFilterHelper.isApprovedPublicProfile(data)) continue;
            normalizePhotoFields(data);
            results.add(data);
          }
        }
      } catch (e) {
        debugPrint('[GuestProfilesFetcher] $col notice: $e');
      }
    }
    return results;
  }
}
