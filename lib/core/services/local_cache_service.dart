import 'package:flutter/foundation.dart';
import 'dart:math';
import 'hive_box_helper.dart';
import '../utils/serialization_sanitizer.dart';

class LocalCacheService {
  static final LocalCacheService instance = LocalCacheService._internal();
  LocalCacheService._internal();

  Future<void> initialize({bool isTest = false, String? testPath}) async {
    await HiveBoxHelper.initializeAll(isTest: isTest, testPath: testPath);
  }

  // --- Device ID ---
  String getOrCreateDeviceId() {
    final box = HiveBoxHelper.getBoxSync(HiveBoxHelper.settingsBox);
    if (box == null) {
      return '${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(1000000)}';
    }
    String? deviceId = box.get('device_id');
    if (deviceId == null) {
      final random = Random();
      deviceId =
          '${DateTime.now().millisecondsSinceEpoch}-${random.nextInt(1000000)}';
      box.put('device_id', deviceId);
    }
    return deviceId;
  }

  // --- Clan Feed Cache ---
  Future<void> cacheClanFeeds(List<Map<String, dynamic>> feeds) async {
    final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.clanFeedBox);
    await box.clear();
    for (int i = 0; i < feeds.length; i++) {
      await box.put(i, feeds[i]);
    }
  }

  List<Map<String, dynamic>> getCachedClanFeeds() {
    final box = HiveBoxHelper.getBoxSync(HiveBoxHelper.clanFeedBox);
    if (box == null) return [];
    return box.values.cast<Map<String, dynamic>>().toList();
  }

  // --- Status Blacklist & Cache Management ---
  Future<void> markStatusDeleted(String statusId) async {
    final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.deletedStatusesBox);
    await box.put(statusId, DateTime.now().toIso8601String());
  }

  Set<String> getDeletedStatusIds() {
    final box = HiveBoxHelper.getBoxSync(HiveBoxHelper.deletedStatusesBox);
    if (box == null) return <String>{};
    return box.keys.map((k) => k.toString()).toSet();
  }

  Future<void> cacheStatuses(List<Map<String, dynamic>> statuses) async {
    final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.statusCacheBox);
    await box.clear();
    for (int i = 0; i < statuses.length; i++) {
      await box.put(i, statuses[i]);
    }
  }

  List<Map<String, dynamic>> getCachedStatuses() {
    final box = HiveBoxHelper.getBoxSync(HiveBoxHelper.statusCacheBox);
    if (box == null) return [];
    return box.values.cast<Map<String, dynamic>>().toList();
  }

  Future<void> purgeStatusFromCache(String statusId) async {
    final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.statusCacheBox);
    final keysToDelete = <dynamic>[];
    for (final key in box.keys) {
      final val = box.get(key);
      if (val is Map && val['id']?.toString() == statusId) {
        keysToDelete.add(key);
      }
    }
    for (final key in keysToDelete) {
      await box.delete(key);
    }
  }

  // --- Profile Blacklist & Cache Management ---
  Future<void> markProfileDeleted(String profileId) async {
    final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.deletedProfilesBox);
    await box.put(profileId, DateTime.now().toIso8601String());
    await purgeProfileFromCache(profileId);
  }

  Set<String> getDeletedProfileIds() {
    final box = HiveBoxHelper.getBoxSync(HiveBoxHelper.deletedProfilesBox);
    if (box == null) return <String>{};
    return box.keys.map((k) => k.toString()).toSet();
  }

  bool isProfileDeleted(String profileId) {
    try {
      final box = HiveBoxHelper.getBoxSync(HiveBoxHelper.deletedProfilesBox);
      if (box == null) return false;
      return box.containsKey(profileId);
    } catch (_) {
      return false;
    }
  }

  Future<void> unmarkProfileDeleted(String profileId) async {
    try {
      final existing = HiveBoxHelper.getBoxSync(HiveBoxHelper.deletedProfilesBox);
      if (existing != null) {
        await existing.delete(profileId);
        return;
      }
      if (!HiveBoxHelper.isInitialized) return;
      final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.deletedProfilesBox);
      await box.delete(profileId);
    } catch (_) {}
  }

  Future<void> purgeProfileFromCache(String profileId) async {
    try {
      final existing = HiveBoxHelper.getBoxSync(HiveBoxHelper.profilesBox);
      if (existing != null) {
        await existing.delete(profileId);
        return;
      }
      if (!HiveBoxHelper.isInitialized) return;
      final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.profilesBox);
      await box.delete(profileId);
    } catch (_) {}
  }

  Future<void> purgeProfilesMatchingEmail(
    String cleanEmail,
    Set<String> deletedIds,
  ) async {
    try {
      final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.profilesBox);
      final toRemove = <dynamic>[];
      for (final key in box.keys) {
        final keyStr = key.toString();
        if (deletedIds.contains(keyStr)) { toRemove.add(key); continue; }
        final val = box.get(key);
        if (val is Map && val['data'] is Map) {
          final e = (val['data']['email'] ?? '').toString().toLowerCase().trim();
          if (cleanEmail.isNotEmpty && e == cleanEmail) toRemove.add(key);
        }
      }
      for (final k in toRemove) { await box.delete(k); }
    } catch (_) {}
  }

  static dynamic sanitizeValue(dynamic val) {
    return SerializationSanitizer.sanitizeForCache(val);
  }

  // --- Profile Cache with TTL ---
  Future<void> cacheUserProfile(String userId, Map<String, dynamic> data) async {
    try {
      final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.profilesBox);
      final cacheData = {
        'data': sanitizeValue(data),
        'cached_at': DateTime.now().toIso8601String(),
      };
      await box.put(userId, cacheData);
    } catch (e) {
      debugPrint('LocalCacheService cacheUserProfile error: $e');
    }
  }

  Map<String, dynamic>? getCachedUserProfile(
    String userId, {
    Duration ttl = const Duration(hours: 4),
    bool allowExpiredFallback = true,
  }) {
    try {
      final box = HiveBoxHelper.getBoxSync(HiveBoxHelper.profilesBox);
      if (box == null) return null;
      final raw = box.get(userId);
      if (raw == null || raw is! Map) return null;

      final profileData = raw['data'];
      if (profileData is! Map) return null;
      final parsed = Map<String, dynamic>.from(profileData);

      final cachedAtStr = raw['cached_at'] as String?;
      if (cachedAtStr != null) {
        final cachedAt = DateTime.tryParse(cachedAtStr);
        if (cachedAt != null && DateTime.now().difference(cachedAt) <= ttl) {
          return parsed;
        }
      }

      if (allowExpiredFallback) {
        return parsed;
      }
    } catch (e) {
      debugPrint('LocalCacheService getCachedUserProfile error: $e');
    }
    return null;
  }

  Future<void> cacheProfilesList(List<Map<String, dynamic>> profiles) async {
    try {
      await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.profilesBox);
      for (final p in profiles) {
        final id = p['id']?.toString();
        if (id != null && id.isNotEmpty) {
          await cacheUserProfile(id, p);
        }
      }
    } catch (e) {
      debugPrint('LocalCacheService cacheProfilesList error: $e');
    }
  }

  List<Map<String, dynamic>> getCachedProfilesList({
    Duration ttl = const Duration(hours: 12),
    bool allowExpiredFallback = true,
  }) {
    try {
      final box = HiveBoxHelper.getBoxSync(HiveBoxHelper.profilesBox);
      if (box == null) return [];
      final List<Map<String, dynamic>> freshResults = [];
      final List<Map<String, dynamic>> allResults = [];
      final now = DateTime.now();

      for (final key in box.keys) {
        final raw = box.get(key);
        if (raw is Map && raw['data'] is Map) {
          final profileMap = Map<String, dynamic>.from(raw['data'] as Map);
          allResults.add(profileMap);

          final cachedAtStr = raw['cached_at'] as String?;
          if (cachedAtStr != null) {
            final cachedAt = DateTime.tryParse(cachedAtStr);
            if (cachedAt != null && now.difference(cachedAt) <= ttl) {
              freshResults.add(profileMap);
            }
          }
        }
      }
      if (freshResults.isNotEmpty) {
        return freshResults;
      }
      if (allowExpiredFallback) {
        return allResults;
      }
      return [];
    } catch (e) {
      debugPrint('LocalCacheService getCachedProfilesList error: $e');
      return [];
    }
  }

  // --- Matches Cache ---
  Future<void> cacheMatchesList(List<Map<String, dynamic>> matches) async {
    try {
      final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.settingsBox);
      await box.put('cached_matches_list', matches);
      await box.put('cached_matches_time', DateTime.now().toIso8601String());
    } catch (e) {
      debugPrint('LocalCacheService cacheMatchesList error: $e');
    }
  }

  List<Map<String, dynamic>> getCachedMatchesList({
    Duration ttl = const Duration(hours: 24),
    bool allowExpiredFallback = true,
  }) {
    try {
      final box = HiveBoxHelper.getBoxSync(HiveBoxHelper.settingsBox);
      if (box == null) return [];
      final rawList = box.get('cached_matches_list');
      if (rawList is! List) return [];

      final parsed = rawList
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();

      final timeStr = box.get('cached_matches_time') as String?;
      if (timeStr != null) {
        final time = DateTime.tryParse(timeStr);
        if (time != null && DateTime.now().difference(time) <= ttl) {
          return parsed;
        }
      }

      if (allowExpiredFallback) {
        return parsed;
      }
      return [];
    } catch (e) {
      debugPrint('LocalCacheService getCachedMatchesList error: $e');
      return [];
    }
  }

  // --- Announcements Cache ---
  Future<void> cacheAnnouncements(List<Map<String, dynamic>> items) async {
    try {
      final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.settingsBox);
      await box.put('cached_announcements', items);
      await box.put('cached_announcements_time', DateTime.now().toIso8601String());
    } catch (_) {}
  }

  List<Map<String, dynamic>>? getCachedAnnouncements({
    Duration ttl = const Duration(hours: 6),
    bool allowExpiredFallback = true,
  }) {
    try {
      final box = HiveBoxHelper.getBoxSync(HiveBoxHelper.settingsBox);
      if (box == null) return null;
      final rawList = box.get('cached_announcements');
      if (rawList is! List) return null;

      final parsed = rawList
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();

      final timeStr = box.get('cached_announcements_time') as String?;
      if (timeStr != null) {
        final time = DateTime.tryParse(timeStr);
        if (time != null && DateTime.now().difference(time) <= ttl) {
          return parsed;
        }
      }

      if (allowExpiredFallback) {
        return parsed;
      }
    } catch (_) {}
    return null;
  }

  // --- Write Action Queueing ---
  Future<void> queueAction(
    String actionType,
    Map<String, dynamic> payload,
  ) async {
    final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.pendingActionsBox);
    await box.add({
      'type': actionType,
      'payload': payload,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  List<Map<dynamic, dynamic>> getPendingActions() {
    final box = HiveBoxHelper.getBoxSync(HiveBoxHelper.pendingActionsBox);
    if (box == null) return [];
    return box.values.cast<Map<dynamic, dynamic>>().toList();
  }

  Future<void> clearPendingActions() async {
    final box = await HiveBoxHelper.ensureBoxOpen(HiveBoxHelper.pendingActionsBox);
    await box.clear();
  }

  /// Clears local Hive caches for profiles and feeds
  Future<void> clearAllProfileCaches() async {
    try {
      for (final b in [HiveBoxHelper.profilesBox, HiveBoxHelper.statusCacheBox, HiveBoxHelper.clanFeedBox]) {
        if (!HiveBoxHelper.isInitialized && HiveBoxHelper.getBoxSync(b) == null) {
          continue;
        }
        final box = await HiveBoxHelper.ensureBoxOpen(b);
        await box.clear();
      }
      debugPrint('[LocalCacheService] All local profile & status caches cleared.');
    } catch (e) {
      debugPrint('[LocalCacheService] Error clearing profile caches: $e');
    }
  }

  /// Completely clears all local storage and Hive boxes
  Future<void> clearEntireLocalStorage() async {
    for (final b in HiveBoxHelper.allBoxes) {
      try {
        final box = await HiveBoxHelper.ensureBoxOpen(b);
        await box.clear();
      } catch (e) {
        debugPrint('[LocalCacheService] Error clearing box $b: $e');
      }
    }
    debugPrint('[LocalCacheService] All local Hive caches cleared successfully.');
  }
}
