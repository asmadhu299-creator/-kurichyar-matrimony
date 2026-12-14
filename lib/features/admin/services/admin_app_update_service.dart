import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../../../core/services/in_app_update/in_app_update_models.dart';
import '../../../core/services/in_app_update/remote_update_resolver.dart';
import '../../../core/services/in_app_update_service.dart';
import 'cloud_storage_apk_service.dart';

/// Represents a single app release entry visible in the Admin Update Manager.
class AdminReleaseRecord {
  final String id;
  final String versionName;
  final int versionCode;
  final String apkUrl;
  final String releaseNotes;
  final String fileSize;
  final String fileName;
  final bool forceUpdate;
  final String createdAtIso;
  final String publishedBy;
  final String source;
  final String? directFirestorePath;
  final String? supabaseId;
  final bool isActiveLive;

  const AdminReleaseRecord({
    required this.id,
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    required this.releaseNotes,
    required this.forceUpdate,
    this.fileSize = '',
    this.fileName = '',
    this.createdAtIso = '',
    this.publishedBy = '',
    this.source = 'history',
    this.directFirestorePath,
    this.supabaseId,
    this.isActiveLive = false,
  });

  String get identityKey =>
      DeletedReleaseBlocklist.releaseKey(versionName, versionCode);

  AdminReleaseRecord copyWith({
    bool? isActiveLive,
    String? source,
    String? fileName,
  }) {
    return AdminReleaseRecord(
      id: id,
      versionName: versionName,
      versionCode: versionCode,
      apkUrl: apkUrl,
      releaseNotes: releaseNotes,
      fileSize: fileSize,
      fileName: fileName ?? this.fileName,
      forceUpdate: forceUpdate,
      createdAtIso: createdAtIso,
      publishedBy: publishedBy,
      source: source ?? this.source,
      directFirestorePath: directFirestorePath,
      supabaseId: supabaseId,
      isActiveLive: isActiveLive ?? this.isActiveLive,
    );
  }

  Map<String, dynamic> toHistoryMap() {
    return {
      'release_id': id,
      'version_name': versionName,
      'version_code': versionCode,
      'apk_url': apkUrl,
      'apk_file_name': fileName,
      'file_name': fileName,
      'release_notes': releaseNotes,
      'file_size': fileSize,
      'force_update': forceUpdate,
      'published_at_iso': createdAtIso,
      'published_by': publishedBy,
    };
  }

  factory AdminReleaseRecord.fromMap(
    Map<String, dynamic> data, {
    String? id,
    required String source,
    String? directFirestorePath,
    String? supabaseId,
    bool isActiveLive = false,
  }) {
    final versionName = AppVersionInfo.extractVersionName(data);
    final versionCode = AppVersionInfo.extractVersionCode(data);
    final rawUrl = (data['apk_url'] ??
            data['apkDownloadUrl'] ??
            data['apk_download_url'] ??
            data['download_url'] ??
            data['downloadUrl'] ??
            data['apkUrl'] ??
            data['url'] ??
            '')
        .toString()
        .trim();
    final releaseNotes = (data['release_notes'] ??
            data['releaseNotes'] ??
            data['notes'] ??
            data['whats_new'] ??
            data['changelog'] ??
            '')
        .toString()
        .trim();
    final fileSize = (data['file_size'] ??
            data['fileSize'] ??
            data['apk_size'] ??
            data['size'] ??
            '')
        .toString()
        .trim();
    final forceUpdate = data['force_update'] == true ||
        data['forceUpdate'] == true ||
        data['is_force_update'] == true ||
        data['isForceUpdate'] == true ||
        data['is_critical'] == true ||
        data['isCritical'] == true;

    final resolvedId = (id ??
            data['release_id'] ??
            data['id'] ??
            '${versionName}_${versionCode}_$source')
        .toString();
    final resolvedFileName = AppVersionInfo.extractFileName(
      data,
      fallbackUrl: rawUrl,
    );

    return AdminReleaseRecord(
      id: resolvedId,
      versionName: versionName,
      versionCode: versionCode,
      apkUrl: rawUrl,
      releaseNotes: releaseNotes,
      fileSize: fileSize,
      fileName: resolvedFileName,
      forceUpdate: forceUpdate,
      createdAtIso: AppVersionInfo.extractUploadedAt(data),
      publishedBy: (data['published_by'] ?? '').toString(),
      source: source,
      directFirestorePath: directFirestorePath,
      supabaseId: supabaseId,
      isActiveLive: isActiveLive,
    );
  }
}

/// Snapshot of currently active release slots and historical release records.
class AdminUpdateOverview {
  final AdminReleaseRecord? activeLiveRelease;
  final List<AdminReleaseRecord> entries;
  final List<String> detectedActiveSources;
  final String lastEnteredVersionName;
  final int lastEnteredVersionCode;
  final String? statusWarning;

  const AdminUpdateOverview({
    this.activeLiveRelease,
    this.entries = const [],
    this.detectedActiveSources = const [],
    this.lastEnteredVersionName = '',
    this.lastEnteredVersionCode = 0,
    this.statusWarning,
  });
}

/// Outcome returned by Admin publish/delete actions.
class AdminUpdateActionResult {
  final bool success;
  final String message;
  final List<String> warnings;

  const AdminUpdateActionResult({
    required this.success,
    required this.message,
    this.warnings = const [],
  });
}

/// Manages publishing and deleting app updates across Firestore (`app_config/*`,
/// optional `app_updates`) and best-effort Supabase `app_updates`.
class AdminAppUpdateService {
  static final AdminAppUpdateService instance = AdminAppUpdateService._();
  AdminAppUpdateService._();

  static const int _maxHistoryEntries = 30;
  static const int _maxBlocklistEntries = 50;

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  Future<AdminUpdateOverview> loadOverview() async {
    if (Firebase.apps.isEmpty) {
      return const AdminUpdateOverview(
        statusWarning: 'Firebase ഇനീഷ്യലൈസ് ചെയ്തിട്ടില്ല.',
      );
    }

    final warnings = <String>[];
    final activeSources = <String>[];
    final entries = <AdminReleaseRecord>[];

    final blocklist = await RemoteUpdateResolver.fetchDeletedBlocklist(firestore: _db);

    // 1. Inspect `app_config/version_releases` history
    final releasesDoc = await RemoteUpdateResolver.getDocServerFirst(
      _db.collection('app_config').doc('version_releases'),
    );
    final releasesData = releasesDoc?.data() ?? <String, dynamic>{};
    final rawList = releasesData['releases'];
    final historyEntries = <AdminReleaseRecord>[];
    if (rawList is Iterable) {
      for (final item in rawList) {
        if (item is Map) {
          final map = Map<String, dynamic>.from(item);
          if (!AppVersionInfo.isDocDeletedOrInactive(map)) {
            historyEntries.add(
              AdminReleaseRecord.fromMap(map, source: 'പ്രസിദ്ധീകരിച്ച പതിപ്പ്'),
            );
          }
        }
      }
    }

    // 2. Inspect active remote slots
    AdminReleaseRecord? resolvedLive;
    final extraSlotRecords = <AdminReleaseRecord>[];

    for (final slot in RemoteUpdateResolver.remoteSlots) {
      final path = RemoteUpdateResolver.slotKey(slot.key, slot.value);
      try {
        final snap = await RemoteUpdateResolver.getDocServerFirst(
          _db.collection(slot.key).doc(slot.value),
        );
        if (snap != null && snap.exists && snap.data() != null) {
          final data = snap.data()!;
          final evaluated = RemoteUpdateResolver.evaluateCandidate(
            data,
            source: path,
            blocklist: blocklist,
          );
          if (evaluated != null) {
            activeSources.add(path);
            final slotRec = AdminReleaseRecord.fromMap(
              data,
              id: 'slot_${slot.key}_${slot.value}',
              source: path,
              directFirestorePath: path,
              isActiveLive: resolvedLive == null,
            );
            if (resolvedLive == null) {
              resolvedLive = slotRec;
            } else if (slotRec.identityKey != resolvedLive.identityKey ||
                slotRec.apkUrl != resolvedLive.apkUrl) {
              extraSlotRecords.add(slotRec);
            }
          }
        }
      } catch (e) {
        if (slot.key == 'app_config') {
          warnings.add('$path വായിക്കുന്നതിൽ തടസ്സം: $e');
        }
      }
    }

    // Also include extra docs from `app_updates` collection if readable
    final extraLegacyDocs = <AdminReleaseRecord>[];
    try {
      final snap = await _db.collection('app_updates').limit(20).get();
      for (final doc in snap.docs) {
        final data = doc.data();
        if (AppVersionInfo.isDocDeletedOrInactive(data)) continue;
        final vName = AppVersionInfo.extractVersionName(data);
        final vCode = AppVersionInfo.extractVersionCode(data);
        if (blocklist.isBlocked(versionName: vName, versionCode: vCode)) continue;
        extraLegacyDocs.add(
          AdminReleaseRecord.fromMap(
            data,
            id: 'app_updates_${doc.id}',
            source: 'app_updates/${doc.id}',
            directFirestorePath: 'app_updates/${doc.id}',
            isActiveLive: resolvedLive != null &&
                resolvedLive.identityKey ==
                    DeletedReleaseBlocklist.releaseKey(vName, vCode),
          ),
        );
      }
    } catch (_) {
      // Optional legacy collection may be restricted in firestore.rules
    }

    // Best-effort fetch Supabase `app_updates` rows if configured in `.env`
    final supabaseRows = await _fetchSupabaseReleases();

    // Mark matching history items as live if they correspond to activeLiveRelease
    final seenKeys = <String>{};
    if (resolvedLive != null) {
      entries.add(resolvedLive);
      seenKeys.add('live:${resolvedLive.identityKey}|${resolvedLive.apkUrl}');
    }
    for (final slotRec in extraSlotRecords) {
      final key = 'slot:${slotRec.identityKey}|${slotRec.apkUrl}';
      if (seenKeys.add(key)) {
        entries.add(slotRec);
      }
    }

    for (final item in historyEntries) {
      final isLive = resolvedLive != null &&
          resolvedLive.identityKey == item.identityKey &&
          resolvedLive.apkUrl.trim() == item.apkUrl.trim();
      final tagged = item.copyWith(isActiveLive: isLive);
      final dedupeKey = 'hist:${tagged.identityKey}|${tagged.apkUrl}';
      if (!isLive && seenKeys.add(dedupeKey)) {
        entries.add(tagged);
      } else if (isLive && entries.isNotEmpty) {
        // Carry over rich history metadata onto the live header if missing
        final live = entries.first;
        if ((live.createdAtIso.isEmpty && tagged.createdAtIso.isNotEmpty) ||
            (live.fileName.isEmpty && tagged.fileName.isNotEmpty)) {
          entries[0] = AdminReleaseRecord(
            id: tagged.id,
            versionName: live.versionName,
            versionCode: live.versionCode,
            apkUrl: live.apkUrl,
            releaseNotes: live.releaseNotes.isNotEmpty ? live.releaseNotes : tagged.releaseNotes,
            fileSize: live.fileSize.isNotEmpty ? live.fileSize : tagged.fileSize,
            fileName: live.fileName.isNotEmpty ? live.fileName : tagged.fileName,
            forceUpdate: live.forceUpdate,
            createdAtIso: live.createdAtIso.isNotEmpty ? live.createdAtIso : tagged.createdAtIso,
            publishedBy: live.publishedBy.isNotEmpty ? live.publishedBy : tagged.publishedBy,
            source: live.source,
            directFirestorePath: live.directFirestorePath,
            isActiveLive: true,
          );
        }
      }
    }

    for (final legacy in extraLegacyDocs) {
      final alreadyListed = entries.any(
        (e) => e.directFirestorePath == legacy.directFirestorePath,
      );
      if (!alreadyListed) {
        entries.add(legacy);
      }
    }

    for (final row in supabaseRows) {
      if (!blocklist.isBlocked(
        versionName: row.versionName,
        versionCode: row.versionCode,
      )) {
        entries.add(row);
      }
    }

    final resolvedLiveFinal = entries.isNotEmpty && entries.first.isActiveLive
        ? entries.first
        : resolvedLive;

    final savedName = (releasesData['last_entered_version_name'] ??
            resolvedLiveFinal?.versionName ??
            '')
        .toString()
        .trim();
    final rawSavedCode = releasesData['last_entered_version_code'];
    int savedCode = rawSavedCode is num
        ? rawSavedCode.toInt()
        : int.tryParse('${rawSavedCode ?? ''}') ?? 0;
    if (savedCode <= 0 && resolvedLiveFinal != null) {
      savedCode = resolvedLiveFinal.versionCode;
    }

    return AdminUpdateOverview(
      activeLiveRelease: resolvedLiveFinal,
      entries: entries,
      detectedActiveSources: activeSources,
      lastEnteredVersionName: savedName,
      lastEnteredVersionCode: savedCode,
      statusWarning: warnings.isEmpty ? null : warnings.join('\n'),
    );
  }

  /// Publishes a release cleanly to `app_config/version_control`, `app_config/version_info`,
  /// supersedes old records in `app_config/version_releases` & `app_updates`, and automatically
  /// deletes the previous APK file(s) from Cloud Storage (Firebase / Supabase Storage).
  Future<AdminUpdateActionResult> publishUpdate({
    required String versionName,
    required int versionCode,
    required String apkUrl,
    required String releaseNotes,
    String fileSize = '',
    String fileName = '',
    bool forceUpdate = false,
  }) async {
    if (Firebase.apps.isEmpty) {
      return const AdminUpdateActionResult(
        success: false,
        message: 'Firebase സജ്ജമല്ല.',
      );
    }

    final cleanVersion = versionName.trim();
    final cleanUrl = apkUrl.trim();
    final cleanNotes = releaseNotes.trim().isNotEmpty
        ? releaseNotes.trim()
        : 'പുതിയ ഫീച്ചറുകളും മെച്ചപ്പെട്ട പ്രകടനവും ഈ പതിപ്പിൽ ലഭ്യമാണ്.';
    final cleanSize = fileSize.trim();
    final cleanFileName = fileName.trim().isNotEmpty
        ? fileName.trim()
        : AppVersionInfo.extractFileNameFromUrl(cleanUrl);

    if (cleanVersion.isEmpty || versionCode <= 0 || cleanUrl.isEmpty) {
      return const AdminUpdateActionResult(
        success: false,
        message: 'ദയവായി ശരിയായ വേർഷൻ നമ്പർ, ബിൽഡ് കോഡ്, APK ലിങ്ക് എന്നിവ നൽകുക.',
      );
    }

    final warnings = <String>[];
    final currentUser = FirebaseAuth.instance.currentUser;
    final adminTag = currentUser?.email ?? currentUser?.uid ?? 'admin';
    final nowIso = DateTime.now().toIso8601String();
    final releaseId = 'rel_${versionCode}_${DateTime.now().millisecondsSinceEpoch}';
    final releaseKey = DeletedReleaseBlocklist.releaseKey(cleanVersion, versionCode);
    final normName = DeletedReleaseBlocklist.normalizeVersionName(cleanVersion);

    final payload = <String, dynamic>{
      'release_id': releaseId,
      'version_name': cleanVersion,
      'versionName': cleanVersion,
      'latest_version': cleanVersion,
      'latestVersionName': cleanVersion,
      'version': cleanVersion,
      'version_code': versionCode,
      'versionCode': versionCode,
      'latest_version_code': versionCode,
      'latestVersionCode': versionCode,
      'build_number': versionCode,
      'apk_url': cleanUrl,
      'apkDownloadUrl': cleanUrl,
      'apk_download_url': cleanUrl,
      'download_url': cleanUrl,
      'downloadUrl': cleanUrl,
      'apkUrl': cleanUrl,
      'apk_file_name': cleanFileName,
      'apkFileName': cleanFileName,
      'file_name': cleanFileName,
      'fileName': cleanFileName,
      'release_notes': cleanNotes,
      'releaseNotes': cleanNotes,
      'notes': cleanNotes,
      'changelog': cleanNotes,
      'file_size': cleanSize,
      'fileSize': cleanSize,
      'force_update': forceUpdate,
      'forceUpdate': forceUpdate,
      'is_force_update': forceUpdate,
      'isForceUpdate': forceUpdate,
      'is_critical': forceUpdate,
      'isCritical': forceUpdate,
      'is_active': true,
      'active': true,
      'is_deleted': false,
      'deleted': false,
      'status': 'active',
      'supersedes_previous': true,
      'published_by': adminTag,
      'published_at_iso': nowIso,
      'uploaded_at_iso': nowIso,
      'updated_at': FieldValue.serverTimestamp(),
    };

    // Gather previous APK URLs & superseded version identifiers before overwriting
    final previousApkUrls = <String>{};
    final supersededCodes = <int>{};
    final supersededKeys = <String>{};
    final supersededNames = <String>{};
    final legacyDocsToDelete = <DocumentReference<Map<String, dynamic>>>[];

    void collectOldData(Map<String, dynamic>? data) {
      if (data == null || data.isEmpty) return;
      final oldUrl = _extractUrl(data);
      if (oldUrl.isNotEmpty && oldUrl != cleanUrl) {
        previousApkUrls.add(oldUrl);
      }
      final oldName = AppVersionInfo.extractVersionName(data);
      final oldCode = AppVersionInfo.extractVersionCode(data);
      final oldKey = DeletedReleaseBlocklist.releaseKey(oldName, oldCode);
      if (oldCode > 0 && oldCode != versionCode) {
        supersededCodes.add(oldCode);
      }
      if ((oldName.isNotEmpty || oldCode > 0) && oldKey != releaseKey) {
        supersededKeys.add(oldKey);
      }
      final oldNorm = DeletedReleaseBlocklist.normalizeVersionName(oldName);
      if (oldCode <= 0 && oldNorm.isNotEmpty && oldNorm != normName) {
        supersededNames.add(oldNorm);
      }
    }

    try {
      final releasesRef = _db.collection('app_config').doc('version_releases');
      final existingDoc = await RemoteUpdateResolver.getDocServerFirst(releasesRef);
      final existingData = existingDoc?.data() ?? <String, dynamic>{};

      for (final slot in RemoteUpdateResolver.remoteSlots) {
        try {
          final snap = await RemoteUpdateResolver.getDocServerFirst(
            _db.collection(slot.key).doc(slot.value),
          );
          if (snap != null && snap.exists) {
            collectOldData(snap.data());
          }
        } catch (_) {}
      }

      try {
        final colSnap = await _db.collection('app_updates').limit(25).get();
        for (final doc in colSnap.docs) {
          collectOldData(doc.data());
          if (doc.id != 'latest') {
            legacyDocsToDelete.add(doc.reference);
          }
        }
      } catch (_) {}

      final rawHistory = existingData['releases'];
      if (rawHistory is Iterable) {
        for (final item in rawHistory) {
          if (item is Map) {
            collectOldData(Map<String, dynamic>.from(item));
          }
        }
      }

      final supabaseRows = await _fetchSupabaseReleases();
      for (final row in supabaseRows) {
        if (row.apkUrl.isNotEmpty && row.apkUrl != cleanUrl) {
          previousApkUrls.add(row.apkUrl);
        }
        if (row.versionCode > 0 && row.versionCode != versionCode) {
          supersededCodes.add(row.versionCode);
        }
        if (row.identityKey != releaseKey) {
          supersededKeys.add(row.identityKey);
        }
      }

      // 1. Overwrite authoritative Firestore `app_config` documents with the new release
      await _db.collection('app_config').doc('version_control').set(payload);
      await _db.collection('app_config').doc('version_info').set(payload);

      // 2. Supersede/remove old update entries in `app_config/version_releases`
      final blocklist = DeletedReleaseBlocklist.fromMap(existingData);
      final updatedCodes = <int>{...blocklist.versionCodes, ...supersededCodes}
        ..remove(versionCode);
      final updatedKeys = <String>{...blocklist.releaseKeys, ...supersededKeys}
        ..remove(releaseKey);
      final updatedNames = <String>{...blocklist.versionNamesNoCode, ...supersededNames}
        ..remove(normName);

      final newHistoryEntry = <String, dynamic>{
        'release_id': releaseId,
        'version_name': cleanVersion,
        'version_code': versionCode,
        'apk_url': cleanUrl,
        'apk_file_name': cleanFileName,
        'file_name': cleanFileName,
        'release_notes': cleanNotes,
        'file_size': cleanSize,
        'force_update': forceUpdate,
        'published_at_iso': nowIso,
        'uploaded_at_iso': nowIso,
        'published_by': adminTag,
      };

      await releasesRef.set({
        'releases': [newHistoryEntry],
        'deleted_version_codes': updatedCodes.take(_maxBlocklistEntries).toList(),
        'deleted_release_keys': updatedKeys.take(_maxBlocklistEntries).toList(),
        'deleted_version_names': updatedNames.take(_maxBlocklistEntries).toList(),
        'last_entered_version_name': cleanVersion,
        'last_entered_version_code': versionCode,
        'updated_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      return AdminUpdateActionResult(
        success: false,
        message: 'അപ്‌ഡേറ്റ് സേവ് ചെയ്യുന്നതിൽ പിശക്: $e',
      );
    }

    // 3. Best-effort overwrite `app_updates/latest` & remove superseded `app_updates` docs
    try {
      await _db.collection('app_updates').doc('latest').set(payload);
      for (final ref in legacyDocsToDelete) {
        try {
          await ref.delete();
        } catch (_) {}
      }
    } catch (_) {
      // Ignored cleanly if Firestore rules only allow `app_config` writes
    }

    // 4. Clean up old Supabase `app_updates` rows & insert the new row (best-effort)
    final supabaseCleanupWarn = await _deleteSupabaseRowsExcept(
      versionCode: versionCode,
      apkUrl: cleanUrl,
    );
    if (supabaseCleanupWarn != null) warnings.add(supabaseCleanupWarn);

    final supabaseInsertWarn = await _insertSupabaseRelease(
      versionName: cleanVersion,
      versionCode: versionCode,
      apkUrl: cleanUrl,
      releaseNotes: cleanNotes,
      forceUpdate: forceUpdate,
    );
    if (supabaseInsertWarn != null) warnings.add(supabaseInsertWarn);

    // 5. Automatically delete previous APK file(s) from Cloud Storage
    final storageSummary = await CloudStorageApkService.deleteMultipleApks(
      previousApkUrls,
      excludeUrls: {cleanUrl},
    );
    warnings.addAll(storageSummary.warnings);

    await InAppUpdateService.instance.refreshUpdateState();

    final storageSuffix = storageSummary.deletedCount > 0
        ? ' പഴയ ${storageSummary.deletedCount} APK ഫയൽ ക്ലൗഡ് സ്റ്റോറേജിൽ നിന്ന് നീക്കം ചെയ്തു.'
        : '';

    return AdminUpdateActionResult(
      success: true,
      message: 'പതിപ്പ് v$cleanVersion ($versionCode) വിജയകരമായി പ്രസിദ്ധീകരിച്ചു.$storageSuffix',
      warnings: warnings,
    );
  }

  /// Completely deletes an update entry AND deletes its APK file from
  /// cloud storage (Supabase Storage / Firebase Storage).
  Future<AdminUpdateActionResult> deleteRelease(AdminReleaseRecord record) async {
    if (Firebase.apps.isEmpty) {
      return const AdminUpdateActionResult(
        success: false,
        message: 'Firebase സജ്ജമല്ല.',
      );
    }

    final warnings = <String>[];
    final targetKey = record.identityKey;
    final urlsToDelete = <String>{
      if (record.apkUrl.trim().isNotEmpty) record.apkUrl.trim(),
    };

    try {
      // 1. Remove from history & record tombstone in `app_config/version_releases`
      final releasesRef = _db.collection('app_config').doc('version_releases');
      final existingDoc = await RemoteUpdateResolver.getDocServerFirst(releasesRef);
      final existingData = existingDoc?.data() ?? <String, dynamic>{};

      final blocklist = DeletedReleaseBlocklist.fromMap(existingData);
      final deletedCodes = <int>[...blocklist.versionCodes];
      if (record.versionCode > 0 && !deletedCodes.contains(record.versionCode)) {
        deletedCodes.insert(0, record.versionCode);
      }

      final deletedKeys = <String>[...blocklist.releaseKeys];
      if (targetKey.isNotEmpty && !deletedKeys.contains(targetKey)) {
        deletedKeys.insert(0, targetKey);
      }

      final deletedNames = <String>[...blocklist.versionNamesNoCode];
      final normName = DeletedReleaseBlocklist.normalizeVersionName(record.versionName);
      if (record.versionCode <= 0 &&
          normName.isNotEmpty &&
          !deletedNames.contains(normName)) {
        deletedNames.insert(0, normName);
      }

      final updatedHistory = <Map<String, dynamic>>[];
      final rawHistory = existingData['releases'];
      if (rawHistory is Iterable) {
        for (final item in rawHistory) {
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          final itemId = (map['release_id'] ?? map['id'] ?? '').toString();
          final itemName = AppVersionInfo.extractVersionName(map);
          final itemCode = AppVersionInfo.extractVersionCode(map);
          final itemKey = DeletedReleaseBlocklist.releaseKey(itemName, itemCode);
          final itemUrl = _extractUrl(map);

          final matchesRecord = (record.id.isNotEmpty && itemId == record.id) ||
              (itemKey == targetKey &&
                  (record.apkUrl.isEmpty || itemUrl == record.apkUrl.trim()));

          if (matchesRecord) {
            if (itemUrl.isNotEmpty) urlsToDelete.add(itemUrl);
          } else {
            updatedHistory.add(map);
          }
        }
      }

      final preservedLastName = (existingData['last_entered_version_name'] ?? '').toString();
      final preservedLastCode = existingData['last_entered_version_code'] ?? 0;

      await releasesRef.set({
        'releases': updatedHistory.take(_maxHistoryEntries).toList(),
        'deleted_version_codes': deletedCodes.take(_maxBlocklistEntries).toList(),
        'deleted_release_keys': deletedKeys.take(_maxBlocklistEntries).toList(),
        'deleted_version_names': deletedNames.take(_maxBlocklistEntries).toList(),
        'last_entered_version_name': preservedLastName,
        'last_entered_version_code': preservedLastCode,
        'updated_at': FieldValue.serverTimestamp(),
      });

      // 2. Delete matching active docs in `app_config`
      for (final docId in ['version_control', 'version_info']) {
        final ref = _db.collection('app_config').doc(docId);
        final snap = await RemoteUpdateResolver.getDocServerFirst(ref);
        if (snap != null && snap.exists && snap.data() != null) {
          final data = snap.data()!;
          final matches = record.isActiveLive ||
              record.directFirestorePath == 'app_config/$docId' ||
              _docMatchesRecord(data, record);
          if (matches) {
            final slotUrl = _extractUrl(data);
            if (slotUrl.isNotEmpty) urlsToDelete.add(slotUrl);
            await ref.delete();
          }
        }
      }

      // 3. Best-effort delete in `app_updates` collection (direct doc + latest)
      final pathsToTryDelete = <String>{
        if (record.directFirestorePath != null &&
            record.directFirestorePath!.startsWith('app_updates/'))
          record.directFirestorePath!,
        'app_updates/latest',
      };

      for (final path in pathsToTryDelete) {
        try {
          final parts = path.split('/');
          if (parts.length == 2) {
            final ref = _db.collection(parts[0]).doc(parts[1]);
            final snap = await ref.get();
            if (snap.exists &&
                (record.isActiveLive ||
                    record.directFirestorePath == path ||
                    (snap.data() != null && _docMatchesRecord(snap.data()!, record)))) {
              final slotUrl = snap.data() != null ? _extractUrl(snap.data()!) : '';
              if (slotUrl.isNotEmpty) urlsToDelete.add(slotUrl);
              await ref.delete();
            }
          }
        } catch (_) {
          warnings.add(
            '$path നീക്കം ചെയ്യാൻ ഫയർസ്റ്റോർ റൂൾ അനുമതിയില്ല — എങ്കിലും ഈ പതിപ്പ് ഇനി ആപ്പിൽ കാണിക്കില്ല.',
          );
        }
      }

      try {
        final colSnap = await _db.collection('app_updates').limit(25).get();
        for (final doc in colSnap.docs) {
          if (_docMatchesRecord(doc.data(), record)) {
            final docUrl = _extractUrl(doc.data());
            if (docUrl.isNotEmpty) urlsToDelete.add(docUrl);
            await doc.reference.delete();
          }
        }
      } catch (_) {}

      // 4. Best-effort Supabase `app_updates` delete
      final supabaseWarn = await _deleteSupabaseRelease(record);
      if (supabaseWarn != null) warnings.add(supabaseWarn);

      // 5. Delete associated APK file(s) from Cloud Storage (Firebase / Supabase Storage)
      final storageSummary = await CloudStorageApkService.deleteMultipleApks(
        urlsToDelete,
      );
      warnings.addAll(storageSummary.warnings);

      await InAppUpdateService.instance.refreshUpdateState();

      final apkSuffix = storageSummary.deletedCount > 0
          ? ' APK ഫയലും ക്ലൗഡ് സ്റ്റോറേജിൽ നിന്ന് നീക്കം ചെയ്തു.'
          : '';

      return AdminUpdateActionResult(
        success: true,
        message: 'പതിപ്പ് v${record.versionName} (${record.versionCode}) നീക്കം ചെയ്തു.$apkSuffix',
        warnings: warnings,
      );
    } catch (e) {
      return AdminUpdateActionResult(
        success: false,
        message: 'നീക്കം ചെയ്യുന്നതിൽ പിശക്: $e',
      );
    }
  }

  /// Emergency one-tap clear of ALL active live update slots (`version_control`,
  /// `version_info`, `app_updates/latest`), Supabase rows, and cloud storage APKs.
  Future<AdminUpdateActionResult> clearAllActiveUpdates() async {
    if (Firebase.apps.isEmpty) {
      return const AdminUpdateActionResult(
        success: false,
        message: 'Firebase സജ്ജമല്ല.',
      );
    }

    final warnings = <String>[];
    final urlsToDelete = <String>{};

    try {
      final releasesRef = _db.collection('app_config').doc('version_releases');
      final existingDoc = await RemoteUpdateResolver.getDocServerFirst(releasesRef);
      final existingData = existingDoc?.data() ?? <String, dynamic>{};
      final blocklist = DeletedReleaseBlocklist.fromMap(existingData);
      final deletedCodes = <int>[...blocklist.versionCodes];
      final deletedKeys = <String>[...blocklist.releaseKeys];

      void collectFromMap(Map<String, dynamic>? data) {
        if (data == null) return;
        final url = _extractUrl(data);
        if (url.isNotEmpty) urlsToDelete.add(url);
        final code = AppVersionInfo.extractVersionCode(data);
        final name = AppVersionInfo.extractVersionName(data);
        if (code > 0 && !deletedCodes.contains(code)) deletedCodes.insert(0, code);
        final key = DeletedReleaseBlocklist.releaseKey(name, code);
        if (key.isNotEmpty && !deletedKeys.contains(key)) deletedKeys.insert(0, key);
      }

      for (final docId in ['version_control', 'version_info']) {
        final ref = _db.collection('app_config').doc(docId);
        final snap = await RemoteUpdateResolver.getDocServerFirst(ref);
        if (snap != null && snap.exists) {
          collectFromMap(snap.data());
          await ref.delete();
        }
      }

      final rawHistory = existingData['releases'];
      if (rawHistory is Iterable) {
        for (final item in rawHistory) {
          if (item is Map) collectFromMap(Map<String, dynamic>.from(item));
        }
      }

      try {
        final colSnap = await _db.collection('app_updates').limit(25).get();
        for (final doc in colSnap.docs) {
          collectFromMap(doc.data());
          await doc.reference.delete();
        }
      } catch (_) {
        try {
          final latestRef = _db.collection('app_updates').doc('latest');
          final snap = await latestRef.get();
          if (snap.exists) {
            collectFromMap(snap.data());
            await latestRef.delete();
          }
        } catch (_) {
          warnings.add('app_updates/latest ഫയർസ്റ്റോർ റൂൾ കാരണം നേരിട്ട് മായ്ക്കാനായില്ല; പക്ഷേ ആപ്പിൽ ബ്ലോക്ക് ചെയ്തിട്ടുണ്ട്.');
        }
      }

      final sbRows = await _fetchSupabaseReleases();
      for (final row in sbRows) {
        if (row.apkUrl.isNotEmpty) urlsToDelete.add(row.apkUrl);
        await _deleteSupabaseRelease(row);
      }

      await releasesRef.set({
        'releases': const [],
        'deleted_version_codes': deletedCodes.take(_maxBlocklistEntries).toList(),
        'deleted_release_keys': deletedKeys.take(_maxBlocklistEntries).toList(),
        'deleted_version_names': existingData['deleted_version_names'] ?? const [],
        'last_entered_version_name': (existingData['last_entered_version_name'] ?? '').toString(),
        'last_entered_version_code': existingData['last_entered_version_code'] ?? 0,
        'updated_at': FieldValue.serverTimestamp(),
      });

      final storageSummary = await CloudStorageApkService.deleteMultipleApks(
        urlsToDelete,
      );
      warnings.addAll(storageSummary.warnings);

      await InAppUpdateService.instance.refreshUpdateState();
      final apkSuffix = storageSummary.deletedCount > 0
          ? ' (${storageSummary.deletedCount} APK ഫയലുകൾ സ്റ്റോറേജിൽ നിന്ന് നീക്കം ചെയ്തു)'
          : '';
      return AdminUpdateActionResult(
        success: true,
        message: 'എല്ലാ സജീവ അപ്‌ഡേറ്റ് നിർദ്ദേശങ്ങളും നീക്കം ചെയ്തു$apkSuffix.',
        warnings: warnings,
      );
    } catch (e) {
      return AdminUpdateActionResult(
        success: false,
        message: 'ക്ലിയർ ചെയ്യുന്നതിൽ പിശക്: $e',
      );
    }
  }

  String _extractUrl(Map<String, dynamic> data) {
    return (data['apk_url'] ??
            data['apkDownloadUrl'] ??
            data['apk_download_url'] ??
            data['download_url'] ??
            data['downloadUrl'] ??
            data['apkUrl'] ??
            data['url'] ??
            '')
        .toString()
        .trim();
  }

  bool _docMatchesRecord(Map<String, dynamic> data, AdminReleaseRecord record) {
    final docName = AppVersionInfo.extractVersionName(data);
    final docCode = AppVersionInfo.extractVersionCode(data);
    final docKey = DeletedReleaseBlocklist.releaseKey(docName, docCode);

    // Match accurately by versionCode / versionName+versionCode rather than URL alone
    if (record.versionCode > 0 && docCode > 0) {
      return docCode == record.versionCode &&
          (record.versionName.isEmpty ||
              docName.isEmpty ||
              DeletedReleaseBlocklist.normalizeVersionName(docName) ==
                  DeletedReleaseBlocklist.normalizeVersionName(record.versionName));
    }
    if (record.versionName.isNotEmpty && docName.isNotEmpty) {
      return docKey == record.identityKey;
    }

    final docUrl = (data['apk_url'] ?? data['apkDownloadUrl'] ?? '').toString().trim();
    return record.apkUrl.isNotEmpty && docUrl == record.apkUrl.trim();
  }

  (String url, String key)? _readSupabaseConfig() {
    if (!dotenv.isInitialized) return null;
    final url = dotenv.env['SUPABASE_URL']?.trim() ?? '';
    final key = dotenv.env['SUPABASE_ANON_KEY']?.trim() ?? '';
    if (url.isEmpty || key.isEmpty) return null;
    return (url.endsWith('/') ? url.substring(0, url.length - 1) : url, key);
  }

  Future<List<AdminReleaseRecord>> _fetchSupabaseReleases() async {
    final cfg = _readSupabaseConfig();
    if (cfg == null) return const [];
    try {
      final uri = Uri.parse(
        '${cfg.$1}/rest/v1/app_updates?select=*&order=created_at.desc&limit=10',
      );
      final resp = await http.get(
        uri,
        headers: {'apikey': cfg.$2, 'Authorization': 'Bearer ${cfg.$2}'},
      ).timeout(const Duration(seconds: 4));

      if (resp.statusCode != 200) return const [];
      final decoded = jsonDecode(resp.body);
      if (decoded is! List) return const [];
      return decoded.whereType<Map>().map((raw) {
        final map = Map<String, dynamic>.from(raw);
        return AdminReleaseRecord.fromMap(
          map,
          id: 'sb_${map['id'] ?? map['apk_url'] ?? ''}',
          source: 'Supabase (app_updates)',
          supabaseId: map['id']?.toString(),
        );
      }).toList();
    } catch (e) {
      debugPrint('AdminAppUpdateService Supabase list notice: $e');
      return const [];
    }
  }

  Future<String?> _insertSupabaseRelease({
    required String versionName,
    required int versionCode,
    required String apkUrl,
    required String releaseNotes,
    required bool forceUpdate,
  }) async {
    final cfg = _readSupabaseConfig();
    if (cfg == null) return null;
    try {
      final uri = Uri.parse('${cfg.$1}/rest/v1/app_updates');
      final resp = await http
          .post(
            uri,
            headers: {
              'apikey': cfg.$2,
              'Authorization': 'Bearer ${cfg.$2}',
              'Content-Type': 'application/json',
              'Prefer': 'return=minimal',
            },
            body: jsonEncode({
              'version_name': versionName,
              'version_code': versionCode,
              'apk_url': apkUrl,
              'release_notes': releaseNotes,
              'force_update': forceUpdate,
            }),
          )
          .timeout(const Duration(seconds: 4));
      if (resp.statusCode >= 400) {
        return 'വെബ്സൈറ്റ് (Supabase app_updates) അപ്‌ഡേറ്റ് ചെയ്യാൻ RLS അനുമതിയില്ല (Firestore അപ്‌ഡേറ്റ് സേവ് ആയി).';
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _deleteSupabaseRowsExcept({
    required int versionCode,
    required String apkUrl,
  }) async {
    final cfg = _readSupabaseConfig();
    if (cfg == null) return null;
    try {
      final rows = await _fetchSupabaseReleases();
      bool hadFailure = false;
      for (final row in rows) {
        if (row.versionCode == versionCode && row.apkUrl == apkUrl) continue;
        final warn = await _deleteSupabaseRelease(row);
        if (warn != null) hadFailure = true;
      }
      if (hadFailure) {
        return 'Supabase app_updates-ലെ പഴയ വരികൾ RLS കാരണം നീക്കം ചെയ്യാനായില്ല.';
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _deleteSupabaseRelease(AdminReleaseRecord record) async {
    final cfg = _readSupabaseConfig();
    if (cfg == null) return null;
    try {
      String query;
      if (record.supabaseId != null && record.supabaseId!.isNotEmpty) {
        query = 'id=eq.${Uri.encodeQueryComponent(record.supabaseId!)}';
      } else if (record.versionCode > 0) {
        query = 'version_code=eq.${record.versionCode}';
      } else if (record.versionName.trim().isNotEmpty) {
        query = 'version_name=eq.${Uri.encodeQueryComponent(record.versionName.trim())}';
      } else if (record.apkUrl.isNotEmpty) {
        query = 'apk_url=eq.${Uri.encodeQueryComponent(record.apkUrl)}';
      } else {
        return null;
      }
      final uri = Uri.parse('${cfg.$1}/rest/v1/app_updates?$query');
      final resp = await http
          .delete(
            uri,
            headers: {'apikey': cfg.$2, 'Authorization': 'Bearer ${cfg.$2}'},
          )
          .timeout(const Duration(seconds: 4));
      if (resp.statusCode >= 400) {
        return 'Supabase app_updates-ലെ പഴയ വരി RLS കാരണം ഓട്ടോമാറ്റിക്കായി നീക്കം ചെയ്യാനായില്ല.';
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
