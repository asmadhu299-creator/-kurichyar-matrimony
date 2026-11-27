import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter/foundation.dart';
import 'dart:math';
import '../utils/serialization_sanitizer.dart';

class LocalCacheService {
  static final LocalCacheService instance = LocalCacheService._internal();
  LocalCacheService._internal();

  static const String _clanFeedBox = 'clan_feeds';
  static const String _profilesBox = 'kurichiyar_profiles';
  static const String _pendingActionsBox = 'pending_actions';
  static const String _settingsBox = 'app_settings';
  static const String _deletedStatusesBox = 'deleted_statuses_blacklist';
  static const String _statusCacheBox = 'cached_status_posts';
  static const String _deletedProfilesBox = 'deleted_profiles_blacklist';

  Future<void> initialize({bool isTest = false, String? testPath}) async {
    if (!isTest) {
      await Hive.initFlutter();
    } else if (testPath != null) {
      Hive.init(testPath);
    }
    await Hive.openBox(_clanFeedBox);
    await Hive.openBox(_profilesBox);
    await Hive.openBox(_pendingActionsBox);
    await Hive.openBox(_settingsBox);
    await Hive.openBox(_deletedStatusesBox);
    await Hive.openBox(_statusCacheBox);
    await Hive.openBox(_deletedProfilesBox);
    debugPrint('Hive Local Cache Initialized');
  }

  // --- Device ID ---
  String getOrCreateDeviceId() {
    final box = Hive.box(_settingsBox);
    String? deviceId = box.get('device_id');
    if (deviceId == null) {
      // Generate a simple UUID-like string
      final random = Random();
      deviceId =
          '${DateTime.now().millisecondsSinceEpoch}-${random.nextInt(1000000)}';
      box.put('device_id', deviceId);
    }
    return deviceId;
  }

  // --- Clan Feed Cache ---
  Future<void> cacheClanFeeds(List<Map<String, dynamic>> feeds) async {
    final box = Hive.box(_clanFeedBox);
    await box.clear();
    for (int i = 0; i < feeds.length; i++) {
      await box.put(i, feeds[i]);
    }
  }

  List<Map<String, dynamic>> getCachedClanFeeds() {
    final box = Hive.box(_clanFeedBox);
    return box.values.cast<Map<String, dynamic>>().toList();
  }

  // --- Status Blacklist & Cache Management ---
  Future<void> markStatusDeleted(String statusId) async {
    final box = Hive.box(_deletedStatusesBox);
    await box.put(statusId, DateTime.now().toIso8601String());
  }

  Set<String> getDeletedStatusIds() {
    final box = Hive.box(_deletedStatusesBox);
    return box.keys.map((k) => k.toString()).toSet();
  }

  Future<void> cacheStatuses(List<Map<String, dynamic>> statuses) async {
    final box = Hive.box(_statusCacheBox);
    await box.clear();
    for (int i = 0; i < statuses.length; i++) {
      await box.put(i, statuses[i]);
    }
  }

  List<Map<String, dynamic>> getCachedStatuses() {
    final box = Hive.box(_statusCacheBox);
    return box.values.cast<Map<String, dynamic>>().toList();
  }

  Future<void> purgeStatusFromCache(String statusId) async {
    final box = Hive.box(_statusCacheBox);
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
    final box = Hive.box(_deletedProfilesBox);
    await box.put(profileId, DateTime.now().toIso8601String());
    await purgeProfileFromCache(profileId);
  }

  Set<String> getDeletedProfileIds() {
    try {
      if (!Hive.isBoxOpen(_deletedProfilesBox)) return <String>{};
      final box = Hive.box(_deletedProfilesBox);
      return box.keys.map((k) => k.toString()).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  bool isProfileDeleted(String profileId) {
    try {
      if (!Hive.isBoxOpen(_deletedProfilesBox)) return false;
      final box = Hive.box(_deletedProfilesBox);
      return box.containsKey(profileId);
    } catch (_) {
      return false;
    }
  }

  Future<void> purgeProfileFromCache(String profileId) async {
    try {
      if (Hive.isBoxOpen(_profilesBox)) {
        final box = Hive.box(_profilesBox);
        await box.delete(profileId);
      }
    } catch (_) {}
  }

  static dynamic sanitizeValue(dynamic val) {
    return SerializationSanitizer.sanitizeForCache(val);
  }

  // --- Profile Cache with TTL (Minimizes Firestore Reads) ---
  Future<void> cacheUserProfile(String userId, Map<String, dynamic> data) async {
    try {
      if (!Hive.isBoxOpen(_profilesBox)) return;
      final box = Hive.box(_profilesBox);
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
      if (!Hive.isBoxOpen(_profilesBox)) return null;
      final box = Hive.box(_profilesBox);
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
      if (!Hive.isBoxOpen(_profilesBox)) return;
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
      if (!Hive.isBoxOpen(_profilesBox)) return [];
      final box = Hive.box(_profilesBox);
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

  // --- Matches Cache for Offline Persistence ---
  Future<void> cacheMatchesList(List<Map<String, dynamic>> matches) async {
    try {
      if (!Hive.isBoxOpen(_settingsBox)) return;
      final box = Hive.box(_settingsBox);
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
      if (!Hive.isBoxOpen(_settingsBox)) return [];
      final box = Hive.box(_settingsBox);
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
      if (!Hive.isBoxOpen(_settingsBox)) return;
      final box = Hive.box(_settingsBox);
      await box.put('cached_announcements', items);
      await box.put('cached_announcements_time', DateTime.now().toIso8601String());
    } catch (_) {}
  }

  List<Map<String, dynamic>>? getCachedAnnouncements({
    Duration ttl = const Duration(hours: 6),
    bool allowExpiredFallback = true,
  }) {
    try {
      if (!Hive.isBoxOpen(_settingsBox)) return null;
      final box = Hive.box(_settingsBox);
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

  // --- Write Action Queueing (Offline Mode) ---
  Future<void> queueAction(
    String actionType,
    Map<String, dynamic> payload,
  ) async {
    final box = Hive.box(_pendingActionsBox);
    await box.add({
      'type': actionType,
      'payload': payload,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  List<Map<dynamic, dynamic>> getPendingActions() {
    final box = Hive.box(_pendingActionsBox);
    return box.values.cast<Map<dynamic, dynamic>>().toList();
  }

  Future<void> clearPendingActions() async {
    final box = Hive.box(_pendingActionsBox);
    await box.clear();
  }

  /// Clears local Hive caches for profiles and feeds so that fresh Firestore data can be loaded
  Future<void> clearAllProfileCaches() async {
    try {
      if (Hive.isBoxOpen(_profilesBox)) {
        await Hive.box(_profilesBox).clear();
      }
      if (Hive.isBoxOpen(_statusCacheBox)) {
        await Hive.box(_statusCacheBox).clear();
      }
      if (Hive.isBoxOpen(_clanFeedBox)) {
        await Hive.box(_clanFeedBox).clear();
      }
      debugPrint('[LocalCacheService] All local profile & status caches cleared.');
    } catch (e) {
      debugPrint('[LocalCacheService] Error clearing profile caches: $e');
    }
  }

  /// Completely clears all local storage, Hive boxes, and cached user data
  /// ensuring a fresh, blank state for production release.
  Future<void> clearEntireLocalStorage() async {
    final boxes = [
      _clanFeedBox,
      _profilesBox,
      _pendingActionsBox,
      _settingsBox,
      _deletedStatusesBox,
      _statusCacheBox,
      _deletedProfilesBox,
    ];
    for (final b in boxes) {
      try {
        if (Hive.isBoxOpen(b)) {
          await Hive.box(b).clear();
        }
      } catch (e) {
        debugPrint('[LocalCacheService] Error clearing box $b: $e');
      }
    }
    debugPrint('[LocalCacheService] All local Hive caches cleared successfully for production release.');
  }
}
