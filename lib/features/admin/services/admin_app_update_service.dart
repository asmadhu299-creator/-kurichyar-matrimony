import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../../core/services/in_app_update/in_app_update_models.dart';
import '../../../core/services/in_app_update/remote_update_resolver.dart';
import '../../../core/services/in_app_update_service.dart';
import 'admin_app_update_models.dart';
import 'admin_supabase_update_helper.dart';
import 'cloud_storage_apk_service.dart';

export 'admin_app_update_models.dart';

/// Manages publishing and deleting app updates across Firestore (`app_config/*`,
/// optional `app_updates`), best-effort Supabase `app_updates`, and Cloud Storage APKs.
class AdminAppUpdateService {
  static final AdminAppUpdateService instance = AdminAppUpdateService._();
  AdminAppUpdateService._();

  static const int _maxHistoryEntries = 30;
  static const int _maxBlocklistEntries = 50;
  static const int _maxPendingCleanupUrls = 30;

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> get _releasesRef =>
      _db.collection('app_config').doc('version_releases');

  Future<AdminUpdateOverview> loadOverview() async {
    if (Firebase.apps.isEmpty) {
      return const AdminUpdateOverview(
        statusWarning: 'Firebase ഇനീഷ്യലൈസ് ചെയ്തിട്ടില്ല.',
      );
    }

    final warnings = <String>[];
    final activeSources = <String>[];
    final entries = <AdminReleaseRecord>[];

    final blocklist =
        await RemoteUpdateResolver.fetchDeletedBlocklist(firestore: _db);

    final releasesDoc =
        await RemoteUpdateResolver.getDocServerFirst(_releasesRef);
    final releasesData = releasesDoc?.data() ?? <String, dynamic>{};
    final historyEntries = _parseHistoryEntries(releasesData['releases']);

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

    final extraLegacyDocs = await _fetchLegacyAppUpdateDocs(
      blocklist: blocklist,
      resolvedLive: resolvedLive,
    );
    final supabaseRows = await AdminSupabaseUpdateHelper.fetchReleases();

    final seenKeys = <String>{};
    if (resolvedLive != null) {
      entries.add(resolvedLive);
      seenKeys.add('live:${resolvedLive.identityKey}|${resolvedLive.apkUrl}');
    }
    for (final slotRec in extraSlotRecords) {
      final key = 'slot:${slotRec.identityKey}|${slotRec.apkUrl}';
      if (seenKeys.add(key)) entries.add(slotRec);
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
        final live = entries.first;
        if ((live.createdAtIso.isEmpty && tagged.createdAtIso.isNotEmpty) ||
            (live.fileName.isEmpty && tagged.fileName.isNotEmpty)) {
          entries[0] = AdminReleaseRecord(
            id: tagged.id,
            versionName: live.versionName,
            versionCode: live.versionCode,
            apkUrl: live.apkUrl,
            releaseNotes:
                live.releaseNotes.isNotEmpty ? live.releaseNotes : tagged.releaseNotes,
            fileSize: live.fileSize.isNotEmpty ? live.fileSize : tagged.fileSize,
            fileName: live.fileName.isNotEmpty ? live.fileName : tagged.fileName,
            forceUpdate: live.forceUpdate,
            createdAtIso:
                live.createdAtIso.isNotEmpty ? live.createdAtIso : tagged.createdAtIso,
            publishedBy:
                live.publishedBy.isNotEmpty ? live.publishedBy : tagged.publishedBy,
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
      if (!alreadyListed) entries.add(legacy);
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

    final pendingUrls = _extractPendingCleanupUrls(
      releasesData,
      excludeActiveUrl: resolvedLiveFinal?.apkUrl,
    );

    return AdminUpdateOverview(
      activeLiveRelease: resolvedLiveFinal,
      entries: entries,
      detectedActiveSources: activeSources,
      pendingCleanupApkUrls: pendingUrls,
      lastEnteredVersionName: savedName,
      lastEnteredVersionCode: savedCode,
      lastPublishedReleaseId:
          (releasesData['last_published_release_id'] ?? resolvedLiveFinal?.id ?? '')
              .toString(),
      statusWarning: warnings.isEmpty ? null : warnings.join('\n'),
    );
  }

  /// Atomically publishes a release to `app_config/version_control`,
  /// `app_config/version_info`, and `app_config/version_releases`, and
  /// automatically deletes previous/replaced APK files from Cloud Storage.
  Future<AdminUpdateActionResult> publishUpdate({
    required String versionName,
    required int versionCode,
    required String apkUrl,
    required String releaseNotes,
    String fileSize = '',
    String fileName = '',
    bool forceUpdate = false,
    Iterable<String> additionalPreviousApkUrls = const [],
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

    final payload = _buildActiveReleasePayload(
      releaseId: releaseId,
      versionName: cleanVersion,
      versionCode: versionCode,
      apkUrl: cleanUrl,
      fileName: cleanFileName,
      releaseNotes: cleanNotes,
      fileSize: cleanSize,
      forceUpdate: forceUpdate,
      adminTag: adminTag,
      nowIso: nowIso,
    );

    final previousApkUrls = <String>{
      for (final u in additionalPreviousApkUrls)
        if (u.trim().isNotEmpty &&
            !CloudStorageApkService.isSameStorageObject(u.trim(), cleanUrl))
          u.trim(),
    };
    final supersededCodes = <int>{};
    final supersededKeys = <String>{};
    final supersededNames = <String>{};
    final legacyDocsToDelete = <DocumentReference<Map<String, dynamic>>>[];

    void collectOldData(Map<String, dynamic>? data) {
      if (data == null || data.isEmpty) return;
      final oldUrl = _extractUrl(data);
      if (oldUrl.isNotEmpty &&
          !CloudStorageApkService.isSameStorageObject(oldUrl, cleanUrl)) {
        previousApkUrls.add(oldUrl);
      }
      final oldName = AppVersionInfo.extractVersionName(data);
      final oldCode = AppVersionInfo.extractVersionCode(data);
      final oldKey = DeletedReleaseBlocklist.releaseKey(oldName, oldCode);
      if (oldCode > 0 && oldCode != versionCode) supersededCodes.add(oldCode);
      if ((oldName.isNotEmpty || oldCode > 0) && oldKey != releaseKey) {
        supersededKeys.add(oldKey);
      }
      final oldNorm = DeletedReleaseBlocklist.normalizeVersionName(oldName);
      if (oldCode <= 0 && oldNorm.isNotEmpty && oldNorm != normName) {
        supersededNames.add(oldNorm);
      }
    }

    Map<String, dynamic> existingReleasesData = <String, dynamic>{};
    try {
      final existingDoc =
          await RemoteUpdateResolver.getDocServerFirst(_releasesRef);
      existingReleasesData = existingDoc?.data() ?? <String, dynamic>{};

      for (final url in _extractPendingCleanupUrls(
        existingReleasesData,
        excludeActiveUrl: cleanUrl,
      )) {
        previousApkUrls.add(url);
      }

      for (final slot in RemoteUpdateResolver.remoteSlots) {
        try {
          final snap = await RemoteUpdateResolver.getDocServerFirst(
            _db.collection(slot.key).doc(slot.value),
          );
          if (snap != null && snap.exists) collectOldData(snap.data());
        } catch (_) {}
      }

      try {
        final colSnap = await _db.collection('app_updates').limit(25).get();
        for (final doc in colSnap.docs) {
          collectOldData(doc.data());
          if (doc.id != 'latest') legacyDocsToDelete.add(doc.reference);
        }
      } catch (_) {}

      final rawHistory = existingReleasesData['releases'];
      if (rawHistory is Iterable) {
        for (final item in rawHistory) {
          if (item is Map) collectOldData(Map<String, dynamic>.from(item));
        }
      }

      final supabaseRows = await AdminSupabaseUpdateHelper.fetchReleases();
      for (final row in supabaseRows) {
        if (row.apkUrl.isNotEmpty &&
            !CloudStorageApkService.isSameStorageObject(row.apkUrl, cleanUrl)) {
          previousApkUrls.add(row.apkUrl);
        }
        if (row.versionCode > 0 && row.versionCode != versionCode) {
          supersededCodes.add(row.versionCode);
        }
        if (row.identityKey != releaseKey) supersededKeys.add(row.identityKey);
      }

      // Atomic batch write ensures active version & blocklist never go out of sync
      final blocklist = DeletedReleaseBlocklist.fromMap(existingReleasesData);
      final updatedCodes = <int>{...blocklist.versionCodes, ...supersededCodes}
        ..remove(versionCode);
      final updatedKeys = <String>{...blocklist.releaseKeys, ...supersededKeys}
        ..remove(releaseKey);
      final updatedNames = <String>{
        ...blocklist.versionNamesNoCode,
        ...supersededNames,
      }..remove(normName);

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

      final batch = _db.batch();
      batch.set(_db.collection('app_config').doc('version_control'), payload);
      batch.set(_db.collection('app_config').doc('version_info'), payload);
      batch.set(_db.collection('app_config').doc('release'), {
        'apkUrl': cleanUrl,
        'versionName': cleanVersion,
        'versionCode': versionCode,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      batch.set(_releasesRef, {
        'releases': [newHistoryEntry],
        'deleted_version_codes': updatedCodes.take(_maxBlocklistEntries).toList(),
        'deleted_release_keys': updatedKeys.take(_maxBlocklistEntries).toList(),
        'deleted_version_names': updatedNames.take(_maxBlocklistEntries).toList(),
        'last_entered_version_name': cleanVersion,
        'last_entered_version_code': versionCode,
        'last_published_release_id': releaseId,
        'pending_cleanup_apk_urls': previousApkUrls.take(_maxPendingCleanupUrls).toList(),
        'updated_at': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } catch (e) {
      return AdminUpdateActionResult(
        success: false,
        message: 'അപ്‌ഡേറ്റ് സേവ് ചെയ്യുന്നതിൽ പിശക്: $e',
      );
    }

    // Best-effort legacy `app_updates` cleanup & Supabase sync
    try {
      await _db.collection('app_updates').doc('latest').set(payload);
      for (final ref in legacyDocsToDelete) {
        try {
          await ref.delete();
        } catch (_) {}
      }
    } catch (_) {}

    final supabaseCleanupWarn = await AdminSupabaseUpdateHelper.deleteRowsExcept(
      versionCode: versionCode,
      apkUrl: cleanUrl,
    );
    if (supabaseCleanupWarn != null) warnings.add(supabaseCleanupWarn);

    final supabaseInsertWarn = await AdminSupabaseUpdateHelper.insertRelease(
      versionName: cleanVersion,
      versionCode: versionCode,
      apkUrl: cleanUrl,
      releaseNotes: cleanNotes,
      forceUpdate: forceUpdate,
    );
    if (supabaseInsertWarn != null) warnings.add(supabaseInsertWarn);

    // Automatically delete previous APK file(s) from Cloud Storage
    final storageSummary = await CloudStorageApkService.deleteMultipleApks(
      previousApkUrls,
      excludeUrls: {cleanUrl},
    );
    warnings.addAll(storageSummary.warnings);

    // Update pending fallback cleanup list with only failed deletions
    await _savePendingCleanupUrls(
      storageSummary.failedUrls.take(_maxPendingCleanupUrls).toList(),
    );

    await InAppUpdateService.instance.refreshUpdateState();

    final storageSuffix = storageSummary.deletedCount > 0
        ? ' പഴയ ${storageSummary.deletedCount} APK ഫയൽ ക്ലൗഡ് സ്റ്റോറേജിൽ നിന്ന് നീക്കം ചെയ്തു.'
        : '';

    return AdminUpdateActionResult(
      success: true,
      message: 'പതിപ്പ് v$cleanVersion ($versionCode) വിജയകരമായി പ്രസിദ്ധീകരിച്ചു.$storageSuffix',
      warnings: warnings,
      failedApkUrls: storageSummary.failedUrls,
      deletedApkCount: storageSummary.deletedCount,
    );
  }

  /// Completely deletes an update entry AND deletes its APK file from cloud storage.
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
      final existingDoc =
          await RemoteUpdateResolver.getDocServerFirst(_releasesRef);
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
                  (record.apkUrl.isEmpty ||
                      CloudStorageApkService.isSameStorageObject(
                        itemUrl,
                        record.apkUrl,
                      )));

          if (matchesRecord) {
            if (itemUrl.isNotEmpty) urlsToDelete.add(itemUrl);
          } else {
            updatedHistory.add(map);
          }
        }
      }

      final preservedLastName =
          (existingData['last_entered_version_name'] ?? '').toString();
      final preservedLastCode = existingData['last_entered_version_code'] ?? 0;
      final existingPending = _extractPendingCleanupUrls(existingData);

      await _releasesRef.set({
        'releases': updatedHistory.take(_maxHistoryEntries).toList(),
        'deleted_version_codes': deletedCodes.take(_maxBlocklistEntries).toList(),
        'deleted_release_keys': deletedKeys.take(_maxBlocklistEntries).toList(),
        'deleted_version_names': deletedNames.take(_maxBlocklistEntries).toList(),
        'last_entered_version_name': preservedLastName,
        'last_entered_version_code': preservedLastCode,
        'pending_cleanup_apk_urls':
            <String>{...existingPending, ...urlsToDelete}.take(_maxPendingCleanupUrls).toList(),
        'updated_at': FieldValue.serverTimestamp(),
      });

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

      await _deleteMatchingLegacyDocs(
        record: record,
        urlsToDelete: urlsToDelete,
        warnings: warnings,
      );

      final supabaseWarn = await AdminSupabaseUpdateHelper.deleteRelease(record);
      if (supabaseWarn != null) warnings.add(supabaseWarn);

      final storageSummary = await CloudStorageApkService.deleteMultipleApks(
        urlsToDelete,
      );
      warnings.addAll(storageSummary.warnings);

      final remainingPending = _mergePendingCleanup(
        existingPending,
        deletedUrls: storageSummary.deletedUrls,
        failedUrls: storageSummary.failedUrls,
      );
      await _savePendingCleanupUrls(remainingPending);

      await InAppUpdateService.instance.refreshUpdateState();

      final apkSuffix = storageSummary.deletedCount > 0
          ? ' APK ഫയലും ക്ലൗഡ് സ്റ്റോറേജിൽ നിന്ന് നീക്കം ചെയ്തു.'
          : '';

      return AdminUpdateActionResult(
        success: true,
        message: 'പതിപ്പ് v${record.versionName} (${record.versionCode}) നീക്കം ചെയ്തു.$apkSuffix',
        warnings: warnings,
        failedApkUrls: storageSummary.failedUrls,
        deletedApkCount: storageSummary.deletedCount,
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
      final existingDoc =
          await RemoteUpdateResolver.getDocServerFirst(_releasesRef);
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

      for (final url in _extractPendingCleanupUrls(existingData)) {
        urlsToDelete.add(url);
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
          warnings.add(
            'app_updates/latest ഫയർസ്റ്റോർ റൂൾ കാരണം നേരിട്ട് മായ്ക്കാനായില്ല; പക്ഷേ ആപ്പിൽ ബ്ലോക്ക് ചെയ്തിട്ടുണ്ട്.',
          );
        }
      }

      final sbRows = await AdminSupabaseUpdateHelper.fetchReleases();
      for (final row in sbRows) {
        if (row.apkUrl.isNotEmpty) urlsToDelete.add(row.apkUrl);
        await AdminSupabaseUpdateHelper.deleteRelease(row);
      }

      await _releasesRef.set({
        'releases': const [],
        'deleted_version_codes': deletedCodes.take(_maxBlocklistEntries).toList(),
        'deleted_release_keys': deletedKeys.take(_maxBlocklistEntries).toList(),
        'deleted_version_names': existingData['deleted_version_names'] ?? const [],
        'last_entered_version_name':
            (existingData['last_entered_version_name'] ?? '').toString(),
        'last_entered_version_code': existingData['last_entered_version_code'] ?? 0,
        'pending_cleanup_apk_urls':
            urlsToDelete.take(_maxPendingCleanupUrls).toList(),
        'updated_at': FieldValue.serverTimestamp(),
      });

      final storageSummary = await CloudStorageApkService.deleteMultipleApks(
        urlsToDelete,
      );
      warnings.addAll(storageSummary.warnings);
      await _savePendingCleanupUrls(
        storageSummary.failedUrls.take(_maxPendingCleanupUrls).toList(),
      );

      await InAppUpdateService.instance.refreshUpdateState();
      final apkSuffix = storageSummary.deletedCount > 0
          ? ' (${storageSummary.deletedCount} APK ഫയലുകൾ സ്റ്റോറേജിൽ നിന്ന് നീക്കം ചെയ്തു)'
          : '';
      return AdminUpdateActionResult(
        success: true,
        message: 'എല്ലാ സജീവ അപ്‌ഡേറ്റ് നിർദ്ദേശങ്ങളും നീക്കം ചെയ്തു$apkSuffix.',
        warnings: warnings,
        failedApkUrls: storageSummary.failedUrls,
        deletedApkCount: storageSummary.deletedCount,
      );
    } catch (e) {
      return AdminUpdateActionResult(
        success: false,
        message: 'ക്ലിയർ ചെയ്യുന്നതിൽ പിശക്: $e',
      );
    }
  }

  /// Safe fallback action: retries deleting any previous APK URLs that failed
  /// automatic cleanup, while strictly protecting the currently active live APK.
  Future<AdminUpdateActionResult> retryPendingApkCleanup() async {
    if (Firebase.apps.isEmpty) {
      return const AdminUpdateActionResult(
        success: false,
        message: 'Firebase സജ്ജമല്ല.',
      );
    }

    try {
      final overview = await loadOverview();
      final activeUrl = overview.activeLiveRelease?.apkUrl.trim() ?? '';
      final targets = overview.pendingCleanupApkUrls;
      if (targets.isEmpty) {
        return const AdminUpdateActionResult(
          success: true,
          message: 'നീക്കം ചെയ്യാൻ ബാക്കിയുള്ള പഴയ APK ഫയലുകളൊന്നുമില്ല.',
        );
      }

      final summary = await CloudStorageApkService.deleteMultipleApks(
        targets,
        excludeUrls: {if (activeUrl.isNotEmpty) activeUrl},
      );

      final remaining = _mergePendingCleanup(
        targets,
        deletedUrls: summary.deletedUrls,
        failedUrls: summary.failedUrls,
        excludeActiveUrl: activeUrl,
      );
      await _savePendingCleanupUrls(remaining);

      if (summary.failedUrls.isEmpty) {
        return AdminUpdateActionResult(
          success: true,
          message:
              'ബാക്കിയുണ്ടായിരുന്ന ${summary.deletedCount} പഴയ APK ഫയലുകൾ ക്ലൗഡ് സ്റ്റോറേജിൽ നിന്ന് നീക്കം ചെയ്തു.',
          warnings: summary.warnings,
          deletedApkCount: summary.deletedCount,
        );
      }
      return AdminUpdateActionResult(
        success: summary.deletedCount > 0,
        message:
            '${summary.deletedCount} നീക്കം ചെയ്തു; ${summary.failedUrls.length} ഫയലുകൾക്ക് സ്റ്റോറേജ് അനുമതി/നെറ്റ്‌വർക്ക് തടസ്സമുണ്ട്.',
        warnings: summary.warnings,
        failedApkUrls: summary.failedUrls,
        deletedApkCount: summary.deletedCount,
      );
    } catch (e) {
      return AdminUpdateActionResult(
        success: false,
        message: 'പഴയ APK ക്ലീനപ്പ് പിശക്: $e',
      );
    }
  }

  /// Clears the pending cleanup list after manual confirmation/resolution.
  Future<AdminUpdateActionResult> dismissPendingApkCleanup() async {
    if (Firebase.apps.isEmpty) {
      return const AdminUpdateActionResult(
        success: false,
        message: 'Firebase സജ്ജമല്ല.',
      );
    }
    try {
      await _savePendingCleanupUrls(const []);
      return const AdminUpdateActionResult(
        success: true,
        message: 'പെൻഡിംഗ് APK ക്ലീനപ്പ് ലിസ്റ്റ് ക്ലിയർ ചെയ്തു.',
      );
    } catch (e) {
      return AdminUpdateActionResult(
        success: false,
        message: 'ലിസ്റ്റ് ക്ലിയർ ചെയ്യുന്നതിൽ പിശക്: $e',
      );
    }
  }

  /// Scans Firebase & Supabase storage for APK binaries and marks the active live APK.
  Future<({List<StoredApkArtifact> artifacts, List<String> warnings})>
      scanStorageApks() async {
    final overview = await loadOverview();
    final activeUrl = overview.activeLiveRelease?.apkUrl.trim() ?? '';
    final scanned = await CloudStorageApkService.listStoredApkArtifacts();
    final tagged = scanned.items.map((item) {
      final isLive = activeUrl.isNotEmpty &&
          CloudStorageApkService.isSameStorageObject(
            item.downloadUrl,
            activeUrl,
          );
      return item.copyWith(isActiveLive: isLive);
    }).toList();
    return (artifacts: tagged, warnings: scanned.warnings);
  }

  /// Manually deletes selected old/orphaned storage APKs while protecting the active APK.
  Future<AdminUpdateActionResult> deleteOrphanStorageApks(
    Iterable<String> targetUrls,
  ) async {
    if (Firebase.apps.isEmpty) {
      return const AdminUpdateActionResult(
        success: false,
        message: 'Firebase സജ്ജമല്ല.',
      );
    }
    try {
      final overview = await loadOverview();
      final activeUrl = overview.activeLiveRelease?.apkUrl.trim() ?? '';
      final summary = await CloudStorageApkService.deleteMultipleApks(
        targetUrls,
        excludeUrls: {if (activeUrl.isNotEmpty) activeUrl},
      );

      final remaining = _mergePendingCleanup(
        overview.pendingCleanupApkUrls,
        deletedUrls: summary.deletedUrls,
        failedUrls: summary.failedUrls,
        excludeActiveUrl: activeUrl,
      );
      await _savePendingCleanupUrls(remaining);

      return AdminUpdateActionResult(
        success: summary.failedUrls.isEmpty,
        message: summary.deletedCount > 0
            ? '${summary.deletedCount} പഴയ APK ഫയൽ(കൾ) സ്റ്റോറേജിൽ നിന്ന് നീക്കം ചെയ്തു.'
            : 'നീക്കം ചെയ്യാവുന്ന പഴയ APK ഫയലുകളൊന്നും മായ്ക്കാനായില്ല.',
        warnings: summary.warnings,
        failedApkUrls: summary.failedUrls,
        deletedApkCount: summary.deletedCount,
      );
    } catch (e) {
      return AdminUpdateActionResult(
        success: false,
        message: 'മാനുവൽ APK ഡിലീറ്റ് പിശക്: $e',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Private Helpers
  // ---------------------------------------------------------------------------

  List<AdminReleaseRecord> _parseHistoryEntries(dynamic rawList) {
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
    return historyEntries;
  }

  Future<List<AdminReleaseRecord>> _fetchLegacyAppUpdateDocs({
    required DeletedReleaseBlocklist blocklist,
    required AdminReleaseRecord? resolvedLive,
  }) async {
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
    } catch (_) {}
    return extraLegacyDocs;
  }

  Future<void> _deleteMatchingLegacyDocs({
    required AdminReleaseRecord record,
    required Set<String> urlsToDelete,
    required List<String> warnings,
  }) async {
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
                  (snap.data() != null &&
                      _docMatchesRecord(snap.data()!, record)))) {
            final slotUrl =
                snap.data() != null ? _extractUrl(snap.data()!) : '';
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
  }

  Map<String, dynamic> _buildActiveReleasePayload({
    required String releaseId,
    required String versionName,
    required int versionCode,
    required String apkUrl,
    required String fileName,
    required String releaseNotes,
    required String fileSize,
    required bool forceUpdate,
    required String adminTag,
    required String nowIso,
  }) {
    return <String, dynamic>{
      'release_id': releaseId,
      'version_name': versionName,
      'versionName': versionName,
      'latest_version': versionName,
      'latestVersionName': versionName,
      'version': versionName,
      'version_code': versionCode,
      'versionCode': versionCode,
      'latest_version_code': versionCode,
      'latestVersionCode': versionCode,
      'build_number': versionCode,
      'apk_url': apkUrl,
      'apkDownloadUrl': apkUrl,
      'apk_download_url': apkUrl,
      'download_url': apkUrl,
      'downloadUrl': apkUrl,
      'apkUrl': apkUrl,
      'apk_file_name': fileName,
      'apkFileName': fileName,
      'file_name': fileName,
      'fileName': fileName,
      'release_notes': releaseNotes,
      'releaseNotes': releaseNotes,
      'notes': releaseNotes,
      'changelog': releaseNotes,
      'file_size': fileSize,
      'fileSize': fileSize,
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
  }

  List<String> _extractPendingCleanupUrls(
    Map<String, dynamic> data, {
    String? excludeActiveUrl,
  }) {
    final raw = data['pending_cleanup_apk_urls'];
    if (raw is! Iterable) return const [];
    final active = excludeActiveUrl?.trim() ?? '';
    final seen = <String>{};
    final result = <String>[];
    for (final entry in raw) {
      final url = entry.toString().trim();
      if (url.isEmpty) continue;
      if (active.isNotEmpty &&
          CloudStorageApkService.isSameStorageObject(url, active)) {
        continue;
      }
      final key = CloudStorageApkService.canonicalStorageObjectKey(url) ?? url;
      if (seen.add(key)) result.add(url);
    }
    return result;
  }

  List<String> _mergePendingCleanup(
    Iterable<String> existing, {
    Iterable<String> deletedUrls = const [],
    Iterable<String> failedUrls = const [],
    String? excludeActiveUrl,
  }) {
    bool matchesAny(String url, Iterable<String> group) {
      for (final item in group) {
        if (CloudStorageApkService.isSameStorageObject(url, item)) return true;
      }
      return false;
    }

    final active = excludeActiveUrl?.trim() ?? '';
    final seen = <String>{};
    final merged = <String>[];

    for (final raw in [...existing, ...failedUrls]) {
      final url = raw.trim();
      if (url.isEmpty) continue;
      if (active.isNotEmpty &&
          CloudStorageApkService.isSameStorageObject(url, active)) {
        continue;
      }
      if (matchesAny(url, deletedUrls) && !matchesAny(url, failedUrls)) {
        continue;
      }
      final key = CloudStorageApkService.canonicalStorageObjectKey(url) ?? url;
      if (seen.add(key)) merged.add(url);
    }
    return merged.take(_maxPendingCleanupUrls).toList();
  }

  Future<void> _savePendingCleanupUrls(List<String> urls) async {
    try {
      await _releasesRef.set(
        {
          'pending_cleanup_apk_urls': urls,
          'updated_at': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (_) {}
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
}
