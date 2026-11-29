import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../../../core/models/models.dart';
import '../../../core/services/local_cache_service.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/utils/photo_helper.dart';

/// Normalizes profile photo checks across all photo alias fields, Firestore, and Hive cache.
/// Prevents false Mandatory Photo screen redirects for users with valid uploaded photos.
class ProfilePhotoCheckHelper {
  static Future<bool> hasValidProfilePhoto({
    UserProfile? profile,
    String? userId,
  }) async {
    final activeUser = profile ?? MockData().currentUser;
    final uid = userId ?? activeUser?.id ?? FirebaseAuth.instance.currentUser?.uid;

    // 1. Check UserProfile object & rawProfileData via getSafePhotoUrl
    if (activeUser != null) {
      final safeUrl = getSafePhotoUrl(activeUser);
      if (_isValidPhotoUrl(safeUrl)) {
        return true;
      }
    }

    if (uid == null || uid.isEmpty) {
      return false;
    }

    // 2. Check local Hive cache
    try {
      final cachedMap = LocalCacheService.instance.getCachedUserProfile(uid, allowExpiredFallback: true);
      if (cachedMap != null) {
        final cachedPhoto = getSafePhotoUrl(cachedMap);
        if (_isValidPhotoUrl(cachedPhoto)) {
          final updated = UserProfile.fromMap(cachedMap);
          MockData().syncProfileData(updated);
          return true;
        }
      }
    } catch (_) {}

    // 3. Query Firestore kurichiyar_profiles & users documents as authoritative source
    try {
      final collections = ['kurichiyar_profiles', 'users'];
      for (final col in collections) {
        final docSnap = await FirebaseFirestore.instance
            .collection(col)
            .doc(uid)
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 3));

        if (docSnap.exists && docSnap.data() != null) {
          final data = docSnap.data()!;
          final docPhoto = getSafePhotoUrl(data);
          if (_isValidPhotoUrl(docPhoto)) {
            final freshProfile = UserProfile.fromMap(data);
            MockData().syncProfileData(freshProfile);
            return true;
          }
        }
      }
    } catch (e) {
      debugPrint('[ProfilePhotoCheckHelper] Firestore check notice: $e');
    }

    return false;
  }

  static bool _isValidPhotoUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed == 'assets/images/default_avatar.png') return false;
    return trimmed.startsWith('http') ||
        trimmed.startsWith('gs://') ||
        trimmed.startsWith('data:image');
  }
}
