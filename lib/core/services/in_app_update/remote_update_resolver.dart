import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'in_app_update_models.dart';

/// Shared single source of truth for resolving active (non-deleted) remote
/// app updates across real-time listeners and one-off checks.
class RemoteUpdateResolver {
  static const List<MapEntry<String, String>> remoteSlots = [
    MapEntry('app_config', 'version_control'),
    MapEntry('app_config', 'version_info'),
    MapEntry('app_updates', 'latest'),
  ];

  static String slotKey(String collection, String doc) => '$collection/$doc';

  /// Fetches a Firestore document from the server first when online so newly
  /// deleted updates are never served from local persistence cache, falling back
  /// to cache only when offline/unavailable.
  static Future<DocumentSnapshot<Map<String, dynamic>>?> getDocServerFirst(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      return await ref.get(const GetOptions(source: Source.server));
    } catch (_) {
      try {
        return await ref.get(const GetOptions(source: Source.cache));
      } catch (_) {
        return null;
      }
    }
  }

  /// Reads the admin tombstone list from `app_config/version_releases`.
  static Future<DeletedReleaseBlocklist> fetchDeletedBlocklist({
    FirebaseFirestore? firestore,
  }) async {
    if (Firebase.apps.isEmpty) return DeletedReleaseBlocklist.empty;
    final db = firestore ?? FirebaseFirestore.instance;
    final doc = await getDocServerFirst(
      db.collection('app_config').doc('version_releases'),
    );
    if (doc == null || !doc.exists) return DeletedReleaseBlocklist.empty;
    return DeletedReleaseBlocklist.fromMap(doc.data());
  }

  /// Evaluates a map payload and returns an [AppVersionInfo] ONLY if it is
  /// active, not marked deleted, and not present in [blocklist].
  static AppVersionInfo? evaluateCandidate(
    Map<String, dynamic>? data, {
    required String source,
    DeletedReleaseBlocklist blocklist = DeletedReleaseBlocklist.empty,
  }) {
    if (data == null || AppVersionInfo.isDocDeletedOrInactive(data)) {
      return null;
    }
    final info = AppVersionInfo.fromMap(data, source: source);
    if (!info.isEligibleForDelivery) return null;
    if (blocklist.isBlocked(
      versionName: info.versionName,
      versionCode: info.versionCode,
    )) {
      return null;
    }
    return info;
  }

  /// Selects the active update from in-memory real-time snapshots, skipping
  /// deleted/inactive docs and blocked versions.
  static AppVersionInfo? selectActiveFromSnapshots(
    Map<String, DocumentSnapshot<Map<String, dynamic>>?> snapshots, {
    DeletedReleaseBlocklist blocklist = DeletedReleaseBlocklist.empty,
  }) {
    final deactivatedCodes = <int>{...blocklist.versionCodes};
    final deactivatedKeys = <String>{...blocklist.releaseKeys};
    final deactivatedNames = <String>{...blocklist.versionNamesNoCode};

    for (final slot in remoteSlots) {
      final key = slotKey(slot.key, slot.value);
      final snap = snapshots[key];
      if (snap == null || !snap.exists || snap.data() == null) continue;
      final data = snap.data()!;

      if (AppVersionInfo.isDocDeletedOrInactive(data)) {
        final vName = AppVersionInfo.extractVersionName(data);
        final vCode = AppVersionInfo.extractVersionCode(data);
        if (vCode > 0) deactivatedCodes.add(vCode);
        if (vName.isNotEmpty || vCode > 0) {
          deactivatedKeys.add(DeletedReleaseBlocklist.releaseKey(vName, vCode));
        }
        if (vCode <= 0 && vName.isNotEmpty) {
          deactivatedNames.add(DeletedReleaseBlocklist.normalizeVersionName(vName));
        }
        continue;
      }

      final combinedBlocklist = DeletedReleaseBlocklist(
        versionCodes: deactivatedCodes,
        releaseKeys: deactivatedKeys,
        versionNamesNoCode: deactivatedNames,
      );
      final info = evaluateCandidate(
        data,
        source: key,
        blocklist: combinedBlocklist,
      );
      if (info != null) return info;
    }
    return null;
  }

  /// Performs a server-first fetch across `app_config/version_control`,
  /// `app_config/version_info`, and `app_updates/latest`, excluding deleted or
  /// blocklisted updates.
  static Future<AppVersionInfo?> fetchActiveVersionInfo({
    FirebaseFirestore? firestore,
  }) async {
    if (Firebase.apps.isEmpty) return null;
    final db = firestore ?? FirebaseFirestore.instance;

    final blocklist = await fetchDeletedBlocklist(firestore: db);
    final snapshots = <String, DocumentSnapshot<Map<String, dynamic>>?>{};

    for (final slot in remoteSlots) {
      final key = slotKey(slot.key, slot.value);
      try {
        final doc = await getDocServerFirst(
          db.collection(slot.key).doc(slot.value),
        );
        snapshots[key] = doc;
      } catch (e) {
        debugPrint('RemoteUpdateResolver [$key] notice: $e');
      }
    }

    return selectActiveFromSnapshots(snapshots, blocklist: blocklist);
  }
}
