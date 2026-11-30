import 'package:flutter/foundation.dart';

/// Data model representing remote app version configuration from Firestore.
class AppVersionInfo {
  final String versionName;
  final int versionCode;
  final String apkUrl;
  final String releaseNotes;
  final bool forceUpdate;
  final String source;

  static const String defaultStoreUrl =
      'https://play.google.com/store/apps/details?id=com.kurichiyar.matrimony';

  const AppVersionInfo({
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    required this.releaseNotes,
    required this.forceUpdate,
    this.source = 'app_config/version_control',
  });

  factory AppVersionInfo.fromMap(Map<String, dynamic> data, {String source = 'app_config/version_control'}) {
    final versionName = (data['version_name'] ??
            data['versionName'] ??
            data['latest_version'] ??
            data['latestVersionName'] ??
            data['version'] ??
            '')
        .toString()
        .trim();

    final rawCode = data['version_code'] ??
        data['versionCode'] ??
        data['latest_version_code'] ??
        data['latestVersionCode'] ??
        data['build_number'] ??
        0;

    int versionCode = 0;
    if (rawCode is num) {
      versionCode = rawCode.toInt();
    } else if (rawCode != null) {
      versionCode = int.tryParse(rawCode.toString()) ?? 0;
    }

    final apkUrl = (data['apk_url'] ??
            data['apkDownloadUrl'] ??
            data['apk_download_url'] ??
            data['playstore_url'] ??
            data['download_url'] ??
            data['url'] ??
            defaultStoreUrl)
        .toString()
        .trim();

    final releaseNotes = (data['release_notes'] ??
            data['releaseNotes'] ??
            data['notes'] ??
            data['whats_new'] ??
            data['changelog'] ??
            'പുതിയ ഫീച്ചറുകളും മെച്ചപ്പെട്ട പ്രകടനവും ഈ പതിപ്പിൽ ലഭ്യമാണ്.')
        .toString()
        .trim();

    final forceUpdate = data['force_update'] == true ||
        data['forceUpdate'] == true ||
        data['is_force_update'] == true ||
        data['is_force_update']?.toString().toLowerCase() == 'true' ||
        data['force_update']?.toString().toLowerCase() == 'true';

    return AppVersionInfo(
      versionName: versionName,
      versionCode: versionCode,
      apkUrl: apkUrl.isNotEmpty ? apkUrl : defaultStoreUrl,
      releaseNotes: releaseNotes,
      forceUpdate: forceUpdate,
      source: source,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'latest_version': versionName,
      'latest_version_code': versionCode,
      'apk_url': apkUrl,
      'release_notes': releaseNotes,
      'force_update': forceUpdate,
      'source': source,
    };
  }

  /// Compares remote version against current installed app version.
  static bool isVersionNewer({
    required String remoteVersionName,
    required int remoteVersionCode,
    required String currentVersionName,
    required int currentVersionCode,
  }) {
    if (remoteVersionName.isEmpty && remoteVersionCode <= 0) return false;

    // 1. Direct version code comparison
    if (remoteVersionCode > 0 && currentVersionCode > 0) {
      if (remoteVersionCode > currentVersionCode) return true;
      if (remoteVersionCode < currentVersionCode) return false;
    }

    // 2. Semantic version comparison
    try {
      final cleanRemote = remoteVersionName.split('+').first.trim();
      final cleanCurrent = currentVersionName.split('+').first.trim();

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
