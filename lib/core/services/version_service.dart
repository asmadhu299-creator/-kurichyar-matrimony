import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'in_app_update/in_app_update_models.dart';
import 'in_app_update/remote_update_resolver.dart';
import '../widgets/update_dialog.dart';

enum UpdateStatus { none, soft, critical }

class AppUpdateInfo {
  final int latestVersionCode;
  final String latestVersionName;
  final bool forceUpdate;
  final String releaseNotes;
  final String apkDownloadUrl;

  const AppUpdateInfo({
    required this.latestVersionCode,
    required this.latestVersionName,
    required this.forceUpdate,
    required this.releaseNotes,
    required this.apkDownloadUrl,
  });

  factory AppUpdateInfo.fromFirestore(Map<String, dynamic> data) {
    final rawCode = data['latestVersionCode'] ??
        data['versionCode'] ??
        data['version_code'];
    int vCode = 0;
    if (rawCode is num) {
      vCode = rawCode.toInt();
    } else if (rawCode != null) {
      vCode = int.tryParse(rawCode.toString()) ?? 0;
    }

    final isForce = data['forceUpdate'] == true ||
        data['isForceUpdate'] == true ||
        data['isCritical'] == true ||
        data['is_critical'] == true;

    return AppUpdateInfo(
      latestVersionCode: vCode,
      latestVersionName: (data['latestVersionName'] ??
              data['versionName'] ??
              data['version'] ??
              '1.0.0')
          .toString(),
      forceUpdate: isForce,
      releaseNotes: (data['releaseNotes'] ??
              data['notes'] ??
              data['changelog'] ??
              'കൂടുതൽ സുരക്ഷിതത്വത്തിനും മികച്ച സേവനത്തിനുമായി പുതിയ അപ്‌ഡേറ്റ് ഇപ്പോൾ ലഭ്യമാണ്.')
          .toString(),
      apkDownloadUrl: (data['apkDownloadUrl'] ??
              data['apkUrl'] ??
              data['downloadUrl'] ??
              data['apk_url'] ??
              '')
          .toString(),
    );
  }
}

class VersionService {
  static final VersionService instance = VersionService._internal();
  VersionService._internal();

  final ValueNotifier<double> downloadProgress = ValueNotifier<double>(0.0);

  /// Fetch remote configuration for version control from Cloud Firestore,
  /// ignoring any deleted/inactive/blocklisted update records.
  Future<AppUpdateInfo?> fetchVersionControl() async {
    try {
      final info = await RemoteUpdateResolver.fetchActiveVersionInfo();
      if (info == null || !info.isEligibleForDelivery) return null;
      return AppUpdateInfo(
        latestVersionCode: info.versionCode,
        latestVersionName: info.versionName,
        forceUpdate: info.forceUpdate,
        releaseNotes: info.releaseNotes,
        apkDownloadUrl: info.apkUrl,
      );
    } catch (e) {
      debugPrint('VersionService: Firestore version_control fetch error: $e');
    }
    return null;
  }

  /// Static convenience method to manually check for updates with a loading indicator & feedback
  static Future<void> checkVersionManually(BuildContext context) async {
    // 1. Android/Web platform check
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("ഇൻ-ആപ്പ് അപ്ഡേറ്റ് ആൻഡ്രോയിഡ് ആപ്പിൽ മാത്രമേ ലഭ്യമാകൂ."),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // 2. ലോഡിംഗ് ഇൻഡിക്കേറ്റർ കാണിക്കുന്നു
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Color(0xFF00154F)),
                SizedBox(width: 18),
                Text(
                  "അപ്ഡേറ്റ് പരിശോധിക്കുന്നു...",
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      // 3. ഫയർബേസിൽ നിന്നുള്ള വെർഷൻ ഡാറ്റ എടുക്കുന്നു
      final updateInfo = await instance.fetchVersionControl();

      // ഡയലോഗ് സുരക്ഷിതമായി ക്ലോസ് ചെയ്യുന്നു
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      if (updateInfo == null || updateInfo.apkDownloadUrl.isEmpty) {
        if (context.mounted) {
          _showToast(context, "അപ്ഡേറ്റ് വിവരങ്ങൾ ലഭ്യമായിട്ടില്ല.");
        }
        return;
      }

      // 4. നിലവിലെ ആപ്പിന്റെ വെർഷൻ കോഡ് എടുക്കുന്നു
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersionCode = int.tryParse(packageInfo.buildNumber) ?? 1;
      final currentVersionName = packageInfo.version;

      // 5. വെർഷൻ താരതമ്യം ചെയ്യുന്നു
      final isNewer = AppVersionInfo.isVersionNewer(
        remoteVersionName: updateInfo.latestVersionName,
        remoteVersionCode: updateInfo.latestVersionCode,
        currentVersionName: currentVersionName,
        currentVersionCode: currentVersionCode,
      );
      if (isNewer) {
        if (context.mounted) {
          UpdateDialog.show(
            context,
            updateInfo: updateInfo,
            currentVersionName: currentVersionName,
            currentVersionCode: currentVersionCode,
          );
        }
      } else {
        // പുതിയ വെർഷൻ ഇല്ലെങ്കിൽ സന്ദേശം കാണിക്കുന്നു
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("നിങ്ങൾ ഏറ്റവും പുതിയ വെർഷനാണ് ഉപയോഗിക്കുന്നത്!"),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        // എറർ വന്നാലും ലോഡിംഗ് ഡയലോഗ് മാറ്റാൻ
        try {
          Navigator.of(context, rootNavigator: true).pop();
        } catch (_) {}

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("പരിശോധിക്കുന്നതിൽ പരാജയപ്പെട്ടു: $e"),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  static void _showToast(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  /// Automatically check for updates on launch and prompt user if a newer version is available
  Future<void> checkForUpdates({
    BuildContext? context,
    bool showNoUpdateDialog = false,
  }) async {
    try {
      // Direct APK installation applies primarily to Android
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

      final updateInfo = await fetchVersionControl();
      if (updateInfo == null || updateInfo.apkDownloadUrl.isEmpty) {
        if (showNoUpdateDialog && context != null && context.mounted) {
          _showUpToDateDialog(context);
        }
        return;
      }

      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersionCode = int.tryParse(packageInfo.buildNumber) ?? 1;
      final currentVersionName = packageInfo.version;

      debugPrint(
        'VersionService Check -> Current: Build $currentVersionCode (v$currentVersionName), Latest: Build ${updateInfo.latestVersionCode} (v${updateInfo.latestVersionName})',
      );

      final isNewer = AppVersionInfo.isVersionNewer(
        remoteVersionName: updateInfo.latestVersionName,
        remoteVersionCode: updateInfo.latestVersionCode,
        currentVersionName: currentVersionName,
        currentVersionCode: currentVersionCode,
      );
      if (isNewer) {
        if (context != null && context.mounted) {
          UpdateDialog.show(
            context,
            updateInfo: updateInfo,
            currentVersionName: currentVersionName,
            currentVersionCode: currentVersionCode,
          );
        }
      } else if (showNoUpdateDialog && context != null && context.mounted) {
        _showUpToDateDialog(context);
      }
    } catch (e) {
      debugPrint('VersionService.checkForUpdates exception: $e');
    }
  }

  void _showUpToDateDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('ആപ്പ് അപ്-ടു-ഡേറ്റ് ആണ്'),
        content: const Text(
          'നിങ്ങൾ നിലവിൽ ആപ്പിന്റെ ഏറ്റവും പുതിയ പതിപ്പാണ് ഉപയോഗിക്കുന്നത്.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ശരി'),
          ),
        ],
      ),
    );
  }

  /// Check if a new version was installed and record it in Firestore `update_logs`
  Future<void> checkAndLogInstalledVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;
      final prefs = await SharedPreferences.getInstance();
      final lastLoggedVersion = prefs.getString(
        'last_logged_installed_version',
      );

      if (lastLoggedVersion != currentVersion) {
        await logUpdateInstallation(currentVersion);
        await prefs.setString('last_logged_installed_version', currentVersion);
      }
    } catch (e) {
      debugPrint('Error checking/logging installed version: $e');
    }
  }

  /// Inserts the user_id and version into the `update_logs` collection in Firestore
  Future<void> logUpdateInstallation(String version) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final platformName = kIsWeb ? 'web' : defaultTargetPlatform.name;

      await FirebaseFirestore.instance.collection('update_logs').add({
        if (user != null) 'user_id': user.uid,
        'installed_version': version,
        'platform': platformName,
        'installed_at': FieldValue.serverTimestamp(),
      });
      debugPrint(
        'Update log inserted successfully into Firestore update_logs for version: $version',
      );
    } catch (e) {
      debugPrint('Failed to insert update log into update_logs: $e');
    }
  }

  Future<UpdateStatus> checkUpdateStatus() async {
    final updateInfo = await fetchVersionControl();
    if (updateInfo == null) return UpdateStatus.none;

    final packageInfo = await PackageInfo.fromPlatform();
    final currentCode = int.tryParse(packageInfo.buildNumber) ?? 1;
    final currentName = packageInfo.version;

    final isNewer = AppVersionInfo.isVersionNewer(
      remoteVersionName: updateInfo.latestVersionName,
      remoteVersionCode: updateInfo.latestVersionCode,
      currentVersionName: currentName,
      currentVersionCode: currentCode,
    );

    if (isNewer) {
      return updateInfo.forceUpdate
          ? UpdateStatus.critical
          : UpdateStatus.soft;
    }
    return UpdateStatus.none;
  }

  Future<void> downloadAndInstallUpdate() async {
    final updateInfo = await fetchVersionControl();
    if (updateInfo == null || updateInfo.apkDownloadUrl.isEmpty) return;

    downloadProgress.value = 0.01;
    try {
      final dir = await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
      final savePath =
          '${dir.path}/update_${updateInfo.latestVersionCode}.apk';

      final dio = Dio();
      await dio.download(
        updateInfo.apkDownloadUrl,
        savePath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            downloadProgress.value = received / total;
          }
        },
      );

      downloadProgress.value = 1.0;
      await logUpdateInstallation(updateInfo.latestVersionName);
      await OpenFilex.open(savePath);
    } catch (e) {
      debugPrint('Error downloading update: $e');
      downloadProgress.value = 0.0;
    }
  }
}
