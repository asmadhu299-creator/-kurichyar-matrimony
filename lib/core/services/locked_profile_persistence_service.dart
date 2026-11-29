import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import 'local_cache_service.dart';
import 'profile_email_lookup_helper.dart';

/// Persists and locks user profile data locally by normalized email.
/// Prevents data loss during weak network, offline state, or Airplane Mode.
class LockedProfilePersistenceService {
  static Future<void> saveLockedProfile(UserProfile profile) async {
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(profile.email);
    if (cleanEmail.isEmpty && profile.id.isEmpty) return;

    // Do not overwrite a valid locked profile with placeholder/blank data
    if (profile.name == 'അംഗം' || profile.name == 'Unknown' || profile.name.trim().isEmpty) {
      final existing = await getLockedProfile(cleanEmail.isNotEmpty ? cleanEmail : profile.id);
      if (existing != null && existing.name.isNotEmpty && existing.name != 'അംഗം') {
        return;
      }
    }

    try {
      final map = profile.toMap();
      final jsonStr = jsonEncode(map);
      final prefs = await SharedPreferences.getInstance();

      if (cleanEmail.isNotEmpty) {
        await prefs.setString('locked_profile_json_$cleanEmail', jsonStr);
        await LocalCacheService.instance.cacheUserProfile(cleanEmail, map);
      }
      if (profile.id.isNotEmpty) {
        await prefs.setString('locked_profile_json_${profile.id}', jsonStr);
        await LocalCacheService.instance.cacheUserProfile(profile.id, map);
      }
      debugPrint('[LockedProfile] Saved profile locally for email: $cleanEmail, id: ${profile.id}');
    } catch (e) {
      debugPrint('[LockedProfile] Save error: $e');
    }
  }

  static Future<UserProfile?> getLockedProfile(String? emailOrUid) async {
    final cleanKey = ProfileEmailLookupHelper.normalizeEmail(emailOrUid);
    final prefs = await SharedPreferences.getInstance();
    final effectiveKey = cleanKey.isNotEmpty
        ? cleanKey
        : (ProfileEmailLookupHelper.normalizeEmail(
            prefs.getString('pending_user_email') ?? prefs.getString('auth_user_email'),
          ));

    final targetKeys = <String>{
      if (effectiveKey.isNotEmpty) effectiveKey,
      if (emailOrUid != null && emailOrUid.trim().isNotEmpty) emailOrUid.trim(),
      if (prefs.getString('pending_user_id') != null) prefs.getString('pending_user_id')!,
      if (prefs.getString('auth_user_id') != null) prefs.getString('auth_user_id')!,
    };

    // 1. Try loading from Hive cache first
    for (final k in targetKeys) {
      try {
        final hiveMap = LocalCacheService.instance.getCachedUserProfile(k, allowExpiredFallback: true);
        if (hiveMap != null && hiveMap['name']?.toString() != 'അംഗം') {
          final p = UserProfile.fromMap(hiveMap);
          if (p.name.isNotEmpty && p.name != 'അംഗം') return p;
        }
      } catch (_) {}
    }

    // 2. Fallback to SharedPreferences immutable JSON string
    for (final k in targetKeys) {
      try {
        final jsonStr = prefs.getString('locked_profile_json_$k');
        if (jsonStr != null && jsonStr.trim().isNotEmpty) {
          final decoded = jsonDecode(jsonStr);
          if (decoded is Map<String, dynamic>) {
            final p = UserProfile.fromMap(decoded);
            if (p.name.isNotEmpty && p.name != 'അംഗം') return p;
          }
        }
      } catch (_) {}
    }

    return null;
  }
}
