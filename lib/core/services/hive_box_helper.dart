import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Helper to safely initialize, open, and access Hive boxes without unopened box errors.
class HiveBoxHelper {
  static const String clanFeedBox = 'clan_feeds';
  static const String profilesBox = 'kurichiyar_profiles';
  static const String pendingActionsBox = 'pending_actions';
  static const String settingsBox = 'app_settings';
  static const String deletedStatusesBox = 'deleted_statuses_blacklist';
  static const String statusCacheBox = 'cached_status_posts';
  static const String deletedProfilesBox = 'deleted_profiles_blacklist';

  static const List<String> allBoxes = [
    clanFeedBox,
    profilesBox,
    pendingActionsBox,
    settingsBox,
    deletedStatusesBox,
    statusCacheBox,
    deletedProfilesBox,
  ];

  static bool isInitialized = false;

  /// Initializes Hive and awaits opening all required boxes
  static Future<void> initializeAll({bool isTest = false, String? testPath}) async {
    try {
      if (!isTest) {
        await Hive.initFlutter();
      } else if (testPath != null) {
        Hive.init(testPath);
      }
      isInitialized = true;
      for (final boxName in allBoxes) {
        await ensureBoxOpen(boxName);
      }
      debugPrint('[HiveBoxHelper] All ${allBoxes.length} Hive boxes initialized and opened.');
    } catch (e) {
      isInitialized = false;
      debugPrint('[HiveBoxHelper] Initialization notice: $e');
    }
  }

  /// Ensures a box is open before access (lazy-open fallback)
  static Future<Box<T>> ensureBoxOpen<T>(String boxName) async {
    if (Hive.isBoxOpen(boxName)) {
      return Hive.box<T>(boxName);
    }
    return await Hive.openBox<T>(boxName);
  }

  /// Safe synchronous box getter. Returns null if box is not open.
  static Box<T>? getBoxSync<T>(String boxName) {
    if (Hive.isBoxOpen(boxName)) {
      return Hive.box<T>(boxName);
    }
    return null;
  }
}
