import 'package:flutter/painting.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/mock_data.dart';
import '../widgets/watermarked_image.dart';
import 'local_cache_service.dart';
import 'profile_email_lookup_helper.dart';

/// Evicts deleted profile records from memory, Hive, SharedPreferences, and image caches.
class AdminProfileCacheCleaner {
  static Future<void> clearAllCaches(Set<String> ids, String cleanEmail) async {
    for (final id in ids) {
      MockData().removeProfile(id);
      await LocalCacheService.instance.purgeProfileFromCache(id);
    }
    await LocalCacheService.instance.purgeProfilesMatchingEmail(cleanEmail, ids);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('cached_guest_profiles');

    final activeEmail = ProfileEmailLookupHelper.normalizeEmail(
      prefs.getString('pending_user_email') ?? prefs.getString('auth_user_email'),
    );
    final activeId = prefs.getString('pending_user_id') ?? prefs.getString('auth_user_id');
    if (ids.contains(activeId) || (cleanEmail.isNotEmpty && cleanEmail == activeEmail)) {
      const keys = [
        'approval_status', 'is_approved', 'isApproved', 'registration_submitted',
        'pending_user_id', 'auth_user_id', 'pending_user_email', 'auth_user_email',
        'pending_user_password', 'registered_category', 'registration_wizard_draft',
      ];
      for (final k in keys) {
        await prefs.remove(k);
      }
      if (ids.contains(MockData().currentUser?.id)) MockData().logout();
    }
    WatermarkedImage.clearWebImageCache();
    PaintingBinding.instance.imageCache.clear();
  }
}
