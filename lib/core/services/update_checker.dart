import 'dart:async';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'in_app_update/remote_update_resolver.dart';
import 'in_app_update_service.dart';
import 'support_contact_service.dart';
import 'version_service.dart';
import '../config/admin_config.dart';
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
      '${AdminConfig.websiteUrl}/download/app.apk';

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
        apkDownloadUrl: SupportContactService.instance.current.buildUrl('/download/app.apk'),
      );
    }

    final remoteInfo = await RemoteUpdateResolver.fetchActiveVersionInfo();
    if (remoteInfo == null || !remoteInfo.isEligibleForDelivery) {
      return UpdateDetails(
        hasUpdate: false,
        currentVersion: currentVersion,
        currentBuildNumber: currentBuild,
        latestVersion: currentVersion,
        latestVersionCode: currentBuild,
        isForceUpdate: false,
        releaseNotes: '',
        apkDownloadUrl: SupportContactService.instance.current.buildUrl('/download/app.apk'),
      );
    }

    final latestVersion = remoteInfo.versionName.isNotEmpty
        ? remoteInfo.versionName
        : currentVersion;
    final latestCode = remoteInfo.versionCode;
    final isForce = remoteInfo.forceUpdate;
    final releaseNotes = remoteInfo.releaseNotes;
    final apkUrl = remoteInfo.apkUrl;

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
      apkDownloadUrl: apkUrl.isNotEmpty
          ? apkUrl
          : SupportContactService.instance.current.buildUrl('/download/app.apk'),
    );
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

      if (cleanLatest.isEmpty || cleanCurrent.isEmpty) return false;
      if (cleanLatest == cleanCurrent) return false;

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
        packageName: 'com.kurichiyar.matrimony',
        version: '1.0.3',
        buildNumber: '3',
      );
    }
  }
}
