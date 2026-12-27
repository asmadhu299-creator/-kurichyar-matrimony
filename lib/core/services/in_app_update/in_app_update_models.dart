import 'package:flutter/foundation.dart';

/// Tracks release tombstones stored in `app_config/version_releases`.
class DeletedReleaseBlocklist {
  final Set<int> versionCodes;
  final Set<String> releaseKeys;
  final Set<String> versionNamesNoCode;

  const DeletedReleaseBlocklist({
    this.versionCodes = const {},
    this.releaseKeys = const {},
    this.versionNamesNoCode = const {},
  });

  static const empty = DeletedReleaseBlocklist();

  factory DeletedReleaseBlocklist.fromMap(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) return empty;
    final codes = <int>{};
    final rawCodes = data['deleted_version_codes'];
    if (rawCodes is Iterable) {
      for (final item in rawCodes) {
        final parsed = item is num ? item.toInt() : int.tryParse('$item');
        if (parsed != null && parsed > 0) codes.add(parsed);
      }
    }

    final keys = <String>{};
    final rawKeys = data['deleted_release_keys'];
    if (rawKeys is Iterable) {
      for (final item in rawKeys) {
        final clean = item.toString().trim().toLowerCase();
        if (clean.isNotEmpty) keys.add(clean);
      }
    }

    final names = <String>{};
    final rawNames = data['deleted_version_names'];
    if (rawNames is Iterable) {
      for (final item in rawNames) {
        final clean = normalizeVersionName(item.toString());
        if (clean.isNotEmpty) names.add(clean);
      }
    }

    return DeletedReleaseBlocklist(
      versionCodes: codes,
      releaseKeys: keys,
      versionNamesNoCode: names,
    );
  }

  static String normalizeVersionName(String raw) {
    return raw.split('+').first.trim().toLowerCase();
  }

  static String releaseKey(String versionName, int versionCode) {
    return '${normalizeVersionName(versionName)}__$versionCode';
  }

  bool isBlocked({
    required String versionName,
    required int versionCode,
  }) {
    if (versionCode > 0 && versionCodes.contains(versionCode)) {
      return true;
    }
    final key = releaseKey(versionName, versionCode);
    if (releaseKeys.contains(key)) {
      return true;
    }
    final normalizedName = normalizeVersionName(versionName);
    if (versionCode <= 0 &&
        normalizedName.isNotEmpty &&
        versionNamesNoCode.contains(normalizedName)) {
      return true;
    }
    return false;
  }
}

/// Data model representing remote app version configuration from Firestore.
class AppVersionInfo {
  final String versionName;
  final int versionCode;
  final String apkUrl;
  final String releaseNotes;
  final bool forceUpdate;
  final String fileSize;
  final String fileName;
  final String uploadedAt;
  final String source;
  final bool isDeleted;
  final bool isActive;

  static const String defaultStoreUrl =
      'https://kurichya-matrimony.web.app/download/app.apk';

  const AppVersionInfo({
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    required this.releaseNotes,
    required this.forceUpdate,
    this.fileSize = '',
    this.fileName = '',
    this.uploadedAt = '',
    this.source = 'app_config/version_control',
    this.isDeleted = false,
    this.isActive = true,
  });

  static bool isDocDeletedOrInactive(Map<String, dynamic> data) {
    if (data.isEmpty) return true;
    if (data['is_deleted'] == true ||
        data['deleted'] == true ||
        data['is_deleted']?.toString().toLowerCase() == 'true' ||
        data['deleted']?.toString().toLowerCase() == 'true') {
      return true;
    }
    if (data['is_active'] == false ||
        data['active'] == false ||
        data['is_active']?.toString().toLowerCase() == 'false' ||
        data['active']?.toString().toLowerCase() == 'false') {
      return true;
    }
    final status = (data['status'] ?? '').toString().trim().toLowerCase();
    if (status == 'deleted' ||
        status == 'unpublished' ||
        status == 'inactive' ||
        status == 'disabled' ||
        status == 'revoked' ||
        status == 'archived') {
      return true;
    }

    final versionName = extractVersionName(data);
    final versionCode = extractVersionCode(data);
    return versionName.isEmpty && versionCode <= 0;
  }

  static String extractVersionName(Map<String, dynamic> data) {
    return (data['version_name'] ??
            data['versionName'] ??
            data['latest_version'] ??
            data['latestVersionName'] ??
            data['version'] ??
            '')
        .toString()
        .trim();
  }

  static int extractVersionCode(Map<String, dynamic> data) {
    final rawCode = data['version_code'] ??
        data['versionCode'] ??
        data['latest_version_code'] ??
        data['latestVersionCode'] ??
        data['build_number'] ??
        0;
    if (rawCode is num) return rawCode.toInt();
    if (rawCode != null) return int.tryParse(rawCode.toString()) ?? 0;
    return 0;
  }

  /// Extracts a human-readable APK file name from metadata fields or download URL.
  static String extractFileName(
    Map<String, dynamic> data, {
    String? fallbackUrl,
  }) {
    final raw = (data['apk_file_name'] ??
            data['apkFileName'] ??
            data['file_name'] ??
            data['fileName'] ??
            '')
        .toString()
        .trim();
    if (raw.isNotEmpty) return raw;

    final candidateUrl = (fallbackUrl ??
            data['apk_url'] ??
            data['apkDownloadUrl'] ??
            data['apk_download_url'] ??
            data['download_url'] ??
            data['downloadUrl'] ??
            data['apkUrl'] ??
            data['url'] ??
            '')
        .toString()
        .trim();
    return extractFileNameFromUrl(candidateUrl);
  }

  static String extractFileNameFromUrl(String rawUrl) {
    final clean = rawUrl.trim();
    if (clean.isEmpty) return '';
    final uri = Uri.tryParse(clean);
    if (uri == null || uri.pathSegments.isEmpty) return '';
    final last = Uri.decodeComponent(uri.pathSegments.last);
    final slashIdx = last.lastIndexOf('/');
    final segment = slashIdx >= 0 ? last.substring(slashIdx + 1) : last;
    return segment.trim();
  }

  static String extractUploadedAt(Map<String, dynamic> data) {
    final raw = data['published_at_iso'] ??
        data['uploaded_at_iso'] ??
        data['uploadedAt'] ??
        data['created_at'] ??
        '';
    if (raw is DateTime) return raw.toIso8601String();
    return raw.toString().trim();
  }

  bool get isEligibleForDelivery => !isDeleted && isActive && apkUrl.trim().isNotEmpty;

  factory AppVersionInfo.fromMap(Map<String, dynamic> data, {String source = 'app_config/version_control'}) {
    final versionName = extractVersionName(data);
    final versionCode = extractVersionCode(data);
    final markedDeletedOrInactive = isDocDeletedOrInactive(data);

    final rawUrl = (data['apk_url'] ??
            data['apkDownloadUrl'] ??
            data['apk_download_url'] ??
            data['playstore_url'] ??
            data['download_url'] ??
            data['downloadUrl'] ??
            data['apkUrl'] ??
            data['url'] ??
            '')
        .toString()
        .trim();

    final apkUrl = rawUrl.isNotEmpty
        ? rawUrl
        : (markedDeletedOrInactive ? '' : defaultStoreUrl);

    final releaseNotes = (data['release_notes'] ??
            data['releaseNotes'] ??
            data['notes'] ??
            data['whats_new'] ??
            data['changelog'] ??
            'പുതിയ ഫീച്ചറുകളും മെച്ചപ്പെട്ട പ്രകടനവും ഈ പതിപ്പിൽ ലഭ്യമാണ്.')
        .toString()
        .trim();

    final fileSize = (data['file_size'] ??
            data['fileSize'] ??
            data['apk_size'] ??
            data['size'] ??
            data['size_mb'] ??
            '')
        .toString()
        .trim();

    final fileName = extractFileName(data, fallbackUrl: apkUrl);
    final uploadedAt = extractUploadedAt(data);

    final forceUpdate = data['force_update'] == true ||
        data['forceUpdate'] == true ||
        data['is_force_update'] == true ||
        data['isForceUpdate'] == true ||
        data['is_critical'] == true ||
        data['isCritical'] == true ||
        data['is_force_update']?.toString().toLowerCase() == 'true' ||
        data['force_update']?.toString().toLowerCase() == 'true';

    final isDeleted = data['is_deleted'] == true || data['deleted'] == true;
    final isActive = !markedDeletedOrInactive;

    return AppVersionInfo(
      versionName: versionName,
      versionCode: versionCode,
      apkUrl: apkUrl,
      releaseNotes: releaseNotes,
      forceUpdate: forceUpdate,
      fileSize: fileSize,
      fileName: fileName,
      uploadedAt: uploadedAt,
      source: source,
      isDeleted: isDeleted,
      isActive: isActive,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'latest_version': versionName,
      'latest_version_code': versionCode,
      'apk_url': apkUrl,
      'release_notes': releaseNotes,
      'force_update': forceUpdate,
      'file_size': fileSize,
      'apk_file_name': fileName,
      'uploaded_at_iso': uploadedAt,
      'source': source,
    };
  }

  /// Strictly compares remote version against current installed app version.
  /// Returns `true` ONLY if the remote version is strictly newer than current installed version.
  static bool isVersionNewer({
    required String remoteVersionName,
    required int remoteVersionCode,
    required String currentVersionName,
    required int currentVersionCode,
  }) {
    if (remoteVersionName.isEmpty && remoteVersionCode <= 0) return false;

    // 1. Direct version code / build number comparison
    if (remoteVersionCode > 0 && currentVersionCode > 0) {
      if (remoteVersionCode > currentVersionCode) return true;
      if (remoteVersionCode < currentVersionCode) return false;
    }

    // 2. Semantic version comparison (e.g. 1.0.4 vs 1.0.3)
    try {
      final cleanRemote = remoteVersionName.split('+').first.trim();
      final cleanCurrent = currentVersionName.split('+').first.trim();

      if (cleanRemote.isEmpty || cleanCurrent.isEmpty) return false;
      if (cleanRemote == cleanCurrent) return false;

      final remoteParts = cleanRemote
          .split('.')
          .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
          .toList();
      final currentParts = cleanCurrent
          .split('.')
          .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
          .toList();

      final maxLen = remoteParts.length > currentParts.length
          ? remoteParts.length
          : currentParts.length;

      for (int i = 0; i < maxLen; i++) {
        final r = i < remoteParts.length ? remoteParts[i] : 0;
        final c = i < currentParts.length ? currentParts[i] : 0;
        if (r > c) return true;
        if (r < c) return false;
      }
      return false;
    } catch (e) {
      debugPrint('Version comparison parse notice: $e');
      return false;
    }
  }
}
