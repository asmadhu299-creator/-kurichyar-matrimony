import '../../../core/services/in_app_update/in_app_update_models.dart';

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

/// Snapshot of currently active release slots, historical records, and any
/// pending storage APK deletions requiring fallback retry.
class AdminUpdateOverview {
  final AdminReleaseRecord? activeLiveRelease;
  final List<AdminReleaseRecord> entries;
  final List<String> detectedActiveSources;
  final List<String> pendingCleanupApkUrls;
  final String lastEnteredVersionName;
  final int lastEnteredVersionCode;
  final String lastPublishedReleaseId;
  final String? statusWarning;

  const AdminUpdateOverview({
    this.activeLiveRelease,
    this.entries = const [],
    this.detectedActiveSources = const [],
    this.pendingCleanupApkUrls = const [],
    this.lastEnteredVersionName = '',
    this.lastEnteredVersionCode = 0,
    this.lastPublishedReleaseId = '',
    this.statusWarning,
  });
}

/// Outcome returned by Admin publish/delete/cleanup actions.
class AdminUpdateActionResult {
  final bool success;
  final String message;
  final List<String> warnings;
  final List<String> failedApkUrls;
  final int deletedApkCount;

  const AdminUpdateActionResult({
    required this.success,
    required this.message,
    this.warnings = const [],
    this.failedApkUrls = const [],
    this.deletedApkCount = 0,
  });
}
