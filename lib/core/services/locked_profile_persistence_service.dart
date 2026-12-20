import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import 'local_cache_service.dart';
import 'profile_email_lookup_helper.dart';
import 'session_identity_guard.dart';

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
      final jsonStr = jsonEncode(
        map,
        toEncodable: (dynamic item) {
          if (item is Timestamp) return item.toDate().toIso8601String();
          if (item is DateTime) return item.toIso8601String();
          if (item is Uint8List) return base64Encode(item);
          try {
            final dynamic dyn = item;
            if (dyn.bytes != null && dyn.bytes is Uint8List) return base64Encode(dyn.bytes as Uint8List);
          } catch (_) {}
          return item.toString();
        },
      );
      final prefs = await SharedPreferences.getInstance();

      if (cleanEmail.isNotEmpty) {
        await prefs.setString('locked_profile_json_$cleanEmail', jsonStr);
        await LocalCacheService.instance.cacheUserProfile(cleanEmail, map);
      }
      if (profile.id.isNotEmpty) {
        await prefs.setString('locked_profile_json_${profile.id}', jsonStr);
        await LocalCacheService.instance.cacheUserProfile(profile.id, map);
      }

      // Sync locked profile backup to Firestore if connected
      if (Firebase.apps.isNotEmpty) {
        final docId = cleanEmail.isNotEmpty ? cleanEmail : profile.id;
        if (docId.isNotEmpty) {
          FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(docId)
              .set(map, SetOptions(merge: true))
              .timeout(const Duration(seconds: 4), onTimeout: () => {})
              .catchError((e) {
            debugPrint('[LockedProfile] Background sync notice: $e');
          });
        }
      }

      debugPrint('[LockedProfile] Saved profile locally for email: $cleanEmail, id: ${profile.id}');
    } catch (e, stack) {
      debugPrint('[LockedProfile] Save error: $e\n$stack');
    }
  }

  static Future<UserProfile?> getLockedProfile(String? emailOrUid) async {
    User? fbUser;
    try {
      if (Firebase.apps.isNotEmpty) {
        fbUser = FirebaseAuth.instance.currentUser;
        if (fbUser == null) {
          return null;
        }
      }
    } catch (_) {}

    final cleanKey = ProfileEmailLookupHelper.normalizeEmail(emailOrUid);
    final prefs = await SharedPreferences.getInstance();
    final canUsePrefs = fbUser == null ||
        SessionIdentityGuard.matchesCachedOwner(
          prefs,
          uid: fbUser.uid,
          email: fbUser.email,
        );
    final fbEmail = fbUser != null
        ? ProfileEmailLookupHelper.normalizeEmail(fbUser.email)
        : '';
    final effectiveKey = cleanKey.isNotEmpty
        ? cleanKey
        : (SessionIdentityGuard.isRealUserEmail(fbEmail)
            ? fbEmail
            : (canUsePrefs
                ? ProfileEmailLookupHelper.normalizeEmail(
                    prefs.getString('pending_user_email') ??
                        prefs.getString('auth_user_email'),
                  )
                : ''));

    final targetKeys = <String>{
      if (effectiveKey.isNotEmpty) effectiveKey,
      if (fbUser != null && SessionIdentityGuard.isRealUserEmail(fbEmail)) fbEmail,
      if (fbUser != null && fbUser.uid.isNotEmpty) fbUser.uid,
      if (emailOrUid != null && emailOrUid.trim().isNotEmpty) emailOrUid.trim(),
      if (canUsePrefs && prefs.getString('pending_user_id') != null)
        prefs.getString('pending_user_id')!,
      if (canUsePrefs && prefs.getString('auth_user_id') != null)
        prefs.getString('auth_user_id')!,
    };

    bool matchesActiveOwner(UserProfile p) {
      if (fbUser != null) {
        return SessionIdentityGuard.profileMatchesFirebaseUser(p, fbUser);
      }
      if (emailOrUid != null && emailOrUid.trim().isNotEmpty) {
        return SessionIdentityGuard.profileMatchesIdentity(
          p,
          uid: emailOrUid,
          email: cleanKey.contains('@') ? cleanKey : null,
        );
      }
      return true;
    }

    if (Firebase.apps.isNotEmpty) {
      for (final k in targetKeys) {
        try {
          final doc = await FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(k).get(const GetOptions(source: Source.serverAndCache)).timeout(const Duration(seconds: 3));
          if (doc.exists && doc.data() != null) {
            final data = doc.data()!;
            if (ProfileEmailLookupHelper.isDeletedMap(data)) {
              await LocalCacheService.instance.purgeProfileFromCache(k);
              await prefs.remove('locked_profile_json_$k');
              return null;
            }
          }
        } catch (_) {}
      }
    }

    // 1. Try loading from Hive cache first (strictly verified against active identity)
    for (final k in targetKeys) {
      try {
        final hiveMap = LocalCacheService.instance.getCachedUserProfile(k, allowExpiredFallback: true);
        if (hiveMap != null && hiveMap['name']?.toString() != 'അംഗം') {
          final p = UserProfile.fromMap(hiveMap);
          if (p.name.isNotEmpty && p.name != 'അംഗം' && matchesActiveOwner(p)) {
            return p;
          }
        }
      } catch (_) {}
    }

    // 2. Fallback to SharedPreferences immutable JSON string (strictly verified)
    for (final k in targetKeys) {
      try {
        final jsonStr = prefs.getString('locked_profile_json_$k');
        if (jsonStr != null && jsonStr.trim().isNotEmpty) {
          final decoded = jsonDecode(jsonStr);
          if (decoded is Map<String, dynamic>) {
            final p = UserProfile.fromMap(decoded);
            if (p.name.isNotEmpty && p.name != 'അംഗം' && matchesActiveOwner(p)) {
              return p;
            }
          }
        }
      } catch (_) {}
    }

    return null;
  }
}
