import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'in_app_update_service.dart';
import 'version_service.dart';
import '../widgets/update_dialog.dart';

/// Data class representing version update details
class UpdateDetails {
  final bool hasUpdate;
  final String currentVersion;
  final int currentBuildNumber;
  final String latestVersion;
  final int latestVersionCode;
  final bool isForceUpdate;
  final String releaseNotes;
  final String apkDownloadUrl;

  const UpdateDetails({
    required this.hasUpdate,
    required this.currentVersion,
    required this.currentBuildNumber,
    required this.latestVersion,
    required this.latestVersionCode,
    required this.isForceUpdate,
    required this.releaseNotes,
    required this.apkDownloadUrl,
  });

  @override
  String toString() =>
      'UpdateDetails(hasUpdate: $hasUpdate, current: $currentVersion+$currentBuildNumber, latest: $latestVersion+$latestVersionCode, force: $isForceUpdate)';
}

/// Official App Update Checker for Kurichiyar Matrimony
/// 
/// Compares the installed app version against Firestore (`app_updates/latest`
/// or `app_config/version_control`) using both versionCode and semantic versioning.
class UpdateChecker {
  /// Toggle this to `true` to simulate an update during local UI testing.
  /// (ടെസ്റ്റ് ചെയ്യാൻ ഇത് `true` ആക്കി വെക്കാം)
  static bool testForceUpdate = false;

  /// Default fallback store / download URL
  static const String defaultStoreUrl =
      'https://play.google.com/store/apps/details?id=com.example.kurichiyar_matrimony';

  /// ഫയർസ്റ്റോറിലെ ഏറ്റവും പുതിയ വേർഷനും നിലവിലെ ആപ്പ് വേർഷനും (v1.0.1) 
  /// തമ്മിൽ താരതമ്യം ചെയ്ത് പുതിയ പതിപ്പ് ലഭ്യമാണോ എന്ന് പരിശോധിക്കുന്നു.
  /// 
  /// Returns `true` if a newer version is published in Firestore.
  static Future<bool> checkForUpdate() async {
    // ടെസ്റ്റ് മോഡ് സജീവമാണെങ്കിൽ ഉടൻ true നൽകുന്നു
    if (testForceUpdate) {
      debugPrint('[UpdateChecker] testForceUpdate is true -> Simulating update available.');
      return true;
    }

    try {
      final details = await getUpdateDetails();
      return details.hasUpdate;
    } catch (e) {
      debugPrint('[UpdateChecker] Error in checkForUpdate: $e');
      return false;
    }
  }

  /// Retrieves comprehensive update details comparing current and remote versions.
  static Future<UpdateDetails> getUpdateDetails() async {
    final packageInfo = await _getPackageInfo();
    final currentVersion = packageInfo.version;
    final currentBuild = int.tryParse(packageInfo.buildNumber) ?? 2;

    // If test mode is enabled, return mock update info
    if (testForceUpdate) {
      return UpdateDetails(
        hasUpdate: true,
        currentVersion: currentVersion,
        currentBuildNumber: currentBuild,
        latestVersion: '1.0.2',
        latestVersionCode: currentBuild + 1,
        isForceUpdate: false,
        releaseNotes: 'ടെസ്റ്റ് അപ്‌ഡേറ്റ്: പുതിയ മാറ്റങ്ങളും സുരക്ഷാ ഫീച്ചറുകളും ലഭ്യമാണ്.',
        apkDownloadUrl: defaultStoreUrl,
      );
    }

    final remoteData = await _fetchRemoteVersionData();
    if (remoteData == null) {
      return UpdateDetails(
        hasUpdate: false,
        currentVersion: currentVersion,
        currentBuildNumber: currentBuild,
        latestVersion: currentVersion,
        latestVersionCode: currentBuild,
        isForceUpdate: false,
        releaseNotes: '',
        apkDownloadUrl: defaultStoreUrl,
      );
    }

    final latestVersion = (remoteData['version_name'] ??
            remoteData['latest_version'] ??
            remoteData['versionName'] ??
            remoteData['version'] ??
            currentVersion)
        .toString()
        .trim();

    final rawCode = remoteData['version_code'] ??
        remoteData['latest_version_code'] ??
        remoteData['versionCode'] ??
        remoteData['build_number'] ??
        0;

    int latestCode = 0;
    if (rawCode is num) {
      latestCode = rawCode.toInt();
    } else if (rawCode != null) {
      latestCode = int.tryParse(rawCode.toString()) ?? 0;
    }

    final isForce = remoteData['forceUpdate'] == true ||
        remoteData['is_critical'] == true ||
        remoteData['isCritical'] == true ||
        remoteData['force_update'] == true;

    final releaseNotes = (remoteData['release_notes'] ??
            remoteData['releaseNotes'] ??
            remoteData['notes'] ??
            remoteData['changelog'] ??
            'കൂടുതൽ സുരക്ഷിതത്വത്തിനും മികച്ച സേവനത്തിനുമായി പുതിയ അപ്‌ഡേറ്റ് ഇപ്പോൾ ലഭ്യമാണ്.')
        .toString()
        .trim();

    final apkUrl = (remoteData['apk_url'] ??
            remoteData['apkDownloadUrl'] ??
            remoteData['download_url'] ??
            remoteData['url'] ??
            defaultStoreUrl)
        .toString()
        .trim();

    final isNewer = isVersionNewer(
      latestVersion: latestVersion,
      latestVersionCode: latestCode,
      currentVersion: currentVersion,
      currentBuild: currentBuild,
    );

    return UpdateDetails(
      hasUpdate: isNewer,
      currentVersion: currentVersion,
      currentBuildNumber: currentBuild,
      latestVersion: latestVersion,
      latestVersionCode: latestCode,
      isForceUpdate: isForce,
      releaseNotes: releaseNotes,
      apkDownloadUrl: apkUrl.isNotEmpty ? apkUrl : defaultStoreUrl,
    );
  }

  /// Checks Firestore collections:
  /// 1. `app_updates/latest`
  /// 2. `app_config/version_control`
  /// 3. `app_config/version_info`
  static Future<Map<String, dynamic>?> _fetchRemoteVersionData() async {
    try {
      // 1. Primary: app_updates/latest
      final doc1 = await FirebaseFirestore.instance
          .collection('app_updates')
          .doc('latest')
          .get(const GetOptions(source: Source.serverAndCache));
      if (doc1.exists && doc1.data() != null) {
        return doc1.data();
      }
    } catch (_) {}

    try {
      // 2. Secondary: app_config/version_control
      final doc2 = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('version_control')
          .get(const GetOptions(source: Source.serverAndCache));
      if (doc2.exists && doc2.data() != null) {
        return doc2.data();
      }
    } catch (_) {}

    try {
      // 3. Fallback: app_config/version_info
      final doc3 = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('version_info')
          .get(const GetOptions(source: Source.serverAndCache));
      if (doc3.exists && doc3.data() != null) {
        return doc3.data();
      }
    } catch (_) {}

    return null;
  }

  /// Compares version code and semantic version parts (e.g. 1.0.2 vs 1.0.1)
  static bool isVersionNewer({
    required String latestVersion,
    required int latestVersionCode,
    required String currentVersion,
    required int currentBuild,
  }) {
    if (latestVersion.isEmpty && latestVersionCode <= 0) return false;

    // 1. Direct version code / build number comparison (Most reliable)
    if (latestVersionCode > 0 && currentBuild > 0) {
      if (latestVersionCode > currentBuild) return true;
      if (latestVersionCode < currentBuild) return false;
    }

    // 2. Semantic version comparison (e.g. 1.0.2 vs 1.0.1)
    try {
      final cleanLatest = latestVersion.split('+').first.trim();
      final cleanCurrent = currentVersion.split('+').first.trim();

      final latestParts = cleanLatest
          .split('.')
          .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
          .toList();
      final currentParts = cleanCurrent
          .split('.')
          .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
          .toList();

      final maxLen = latestParts.length > currentParts.length
          ? latestParts.length
          : currentParts.length;

      for (int i = 0; i < maxLen; i++) {
        final l = i < latestParts.length ? latestParts[i] : 0;
        final c = i < currentParts.length ? currentParts[i] : 0;
        if (l > c) return true;
        if (l < c) return false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Convenience method to prompt the user with the update modal/dialog
  static Future<void> showUpdatePrompt(
    BuildContext context, {
    bool forcePrompt = false,
  }) async {
    final details = await getUpdateDetails();
    if (!details.hasUpdate && !forcePrompt) return;

    if (!context.mounted) return;

    if (details.isForceUpdate) {
      // Critical / Force update dialog
      await UpdateDialog.show(
        context,
        updateInfo: AppUpdateInfo(
          latestVersionCode: details.latestVersionCode,
          latestVersionName: details.latestVersion,
          forceUpdate: true,
          releaseNotes: details.releaseNotes,
          apkDownloadUrl: details.apkDownloadUrl,
        ),
        currentVersionName: details.currentVersion,
        currentVersionCode: details.currentBuildNumber,
      );
    } else {
      // Non-blocking Telegram style bottom sheet
      InAppUpdateService.instance.showTelegramStyleUpdateSheet(
        context,
        latestVersion: details.latestVersion,
        currentVersion: details.currentVersion,
        apkUrl: details.apkDownloadUrl,
        releaseNotes: details.releaseNotes,
        versionCode: details.latestVersionCode,
      );
    }
  }

  static Future<PackageInfo> _getPackageInfo() async {
    try {
      return await PackageInfo.fromPlatform();
    } catch (_) {
      return PackageInfo(
        appName: 'Kurichiyar Matrimony',
        packageName: 'com.example.kurichiyar_matrimony',
        version: '1.0.1',
        buildNumber: '2',
      );
    }
  }
}
