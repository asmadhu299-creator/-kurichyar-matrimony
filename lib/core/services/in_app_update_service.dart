import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'in_app_update/in_app_update_models.dart';
import 'in_app_update/in_app_update_sheet.dart';
import 'in_app_update/remote_update_resolver.dart';

/// Centralized Realtime In-App Update Service
///
/// Listens to real-time `snapshots()` from `app_config/version_control` (and `version_info` / `app_updates/latest`)
/// plus `app_config/version_releases` tombstones updated from the Admin panel.
///
/// Compares strictly against `package_info_plus` (`pubspec.yaml` version) and immediately updates real-time notifier state.
class InAppUpdateService {
  static final InAppUpdateService instance = InAppUpdateService._internal();
  InAppUpdateService._internal();

  static const String defaultStoreUrl = AppVersionInfo.defaultStoreUrl;

  /// Realtime ValueNotifiers for reactive UI updates across Settings & App Header
  static final ValueNotifier<bool> hasUpdateNotifier = ValueNotifier<bool>(false);
  static final ValueNotifier<Map<String, dynamic>?> latestUpdateDataNotifier =
      ValueNotifier<Map<String, dynamic>?>(null);

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _versionControlSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _versionInfoSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _latestDocSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _releasesBlocklistSubscription;

  final Map<String, DocumentSnapshot<Map<String, dynamic>>?> _snapshotCache = {};
  DeletedReleaseBlocklist _cachedBlocklist = DeletedReleaseBlocklist.empty;
  int _currentVersionCode = 1;
  String _currentVersionName = '1.0.3';

  int? _dismissedVersionCode;
  String? _dismissedVersionName;

  Future<void> _loadDismissedState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _dismissedVersionCode = prefs.getInt('dismissed_update_version_code');
      _dismissedVersionName = prefs.getString('dismissed_update_version_name');
    } catch (_) {}
  }

  Future<void> markVersionDismissed(int code, String name) async {
    _dismissedVersionCode = code;
    _dismissedVersionName = name;
    hasUpdateNotifier.value = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (code > 0) await prefs.setInt('dismissed_update_version_code', code);
      if (name.isNotEmpty) await prefs.setString('dismissed_update_version_name', name);
    } catch (_) {}
  }

  /// Initializes real-time Firestore listeners for version control & deletion tombstones.
  void initRealtimeUpdateListener() async {
    if (Firebase.apps.isEmpty) return;
    try {
      await _loadDismissedState();
      final packageInfo = await _getPackageInfo();
      _currentVersionCode = int.tryParse(packageInfo.buildNumber) ?? 1;
      _currentVersionName = packageInfo.version;

      debugPrint(
        'InAppUpdateService: Realtime listener initialized -> Current App: v$_currentVersionName ($_currentVersionCode)',
      );

      dispose();

      final db = FirebaseFirestore.instance;

      // 0. Tombstone / deleted releases blocklist (`app_config/version_releases`)
      try {
        _releasesBlocklistSubscription = db
            .collection('app_config')
            .doc('version_releases')
            .snapshots()
            .listen((docSnap) {
          _cachedBlocklist = docSnap.exists
              ? DeletedReleaseBlocklist.fromMap(docSnap.data())
              : DeletedReleaseBlocklist.empty;
          _recomputeRealtimeState();
        }, onError: (_) {});
      } catch (_) {}

      StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? listenToSlot(
        String collection,
        String docId,
      ) {
        final key = RemoteUpdateResolver.slotKey(collection, docId);
        try {
          return db.collection(collection).doc(docId).snapshots().listen(
            (docSnap) {
              _snapshotCache[key] = docSnap;
              _recomputeRealtimeState();
            },
            onError: (e) {
              debugPrint('InAppUpdateService [$key] stream notice: $e');
              _snapshotCache[key] = null;
              _recomputeRealtimeState();
            },
          );
        } catch (e) {
          debugPrint('InAppUpdateService [$key] listener notice: $e');
          return null;
        }
      }

      // 1. Primary: collection 'app_config' -> doc 'version_control'
      _versionControlSubscription = listenToSlot('app_config', 'version_control');

      // 2. Secondary fallback: collection 'app_config' -> doc 'version_info'
      _versionInfoSubscription = listenToSlot('app_config', 'version_info');

      // 3. Legacy fallback: collection 'app_updates' -> doc 'latest'
      _latestDocSubscription = listenToSlot('app_updates', 'latest');
    } catch (e) {
      debugPrint('InAppUpdateService: initRealtimeUpdateListener failed: $e');
    }
  }

  void dispose() {
    _versionControlSubscription?.cancel();
    _versionInfoSubscription?.cancel();
    _latestDocSubscription?.cancel();
    _releasesBlocklistSubscription?.cancel();
    _snapshotCache.clear();
  }

  void _recomputeRealtimeState() {
    final info = RemoteUpdateResolver.selectActiveFromSnapshots(
      _snapshotCache,
      blocklist: _cachedBlocklist,
    );
    if (info == null) {
      hasUpdateNotifier.value = false;
      latestUpdateDataNotifier.value = null;
      return;
    }
    _applyEvaluatedInfo(
      info,
      currentVersionCode: _currentVersionCode,
      currentVersionName: _currentVersionName,
    );
  }

  void _applyEvaluatedInfo(
    AppVersionInfo info, {
    required int currentVersionCode,
    required String currentVersionName,
  }) {
    final isNewer = AppVersionInfo.isVersionNewer(
      remoteVersionName: info.versionName,
      remoteVersionCode: info.versionCode,
      currentVersionName: currentVersionName,
      currentVersionCode: currentVersionCode,
    );

    debugPrint(
      'InAppUpdateService [${info.source}]: Evaluated -> v${info.versionName} (${info.versionCode}), '
      'ForceUpdate: ${info.forceUpdate}, IsNewer: $isNewer',
    );

    if (isNewer && info.isEligibleForDelivery) {
      final isDismissed = !info.forceUpdate &&
          ((info.versionCode > 0 && info.versionCode == _dismissedVersionCode) ||
              (info.versionName.isNotEmpty && info.versionName == _dismissedVersionName));

      latestUpdateDataNotifier.value = info.toMap();
      hasUpdateNotifier.value = !isDismissed;
    } else {
      hasUpdateNotifier.value = false;
      latestUpdateDataNotifier.value = null;
    }
  }

  /// Refreshes local notifier state immediately from the server (used after Admin publish/delete).
  Future<void> refreshUpdateState() async {
    if (Firebase.apps.isEmpty) {
      hasUpdateNotifier.value = false;
      latestUpdateDataNotifier.value = null;
      return;
    }
    try {
      await _loadDismissedState();
      final info = await fetchRemoteVersionInfo();
      final packageInfo = await _getPackageInfo();
      final currentName = packageInfo.version;
      final currentCode = int.tryParse(packageInfo.buildNumber) ?? 1;
      if (info == null) {
        hasUpdateNotifier.value = false;
        latestUpdateDataNotifier.value = null;
        return;
      }
      _applyEvaluatedInfo(
        info,
        currentVersionCode: currentCode,
        currentVersionName: currentName,
      );
    } catch (_) {}
  }

  /// One-off manual check triggered from Settings or startup.
  Future<void> checkForUpdates(
    BuildContext context, {
    bool forceCheck = false,
    bool showNoUpdateToast = false,
  }) async {
    if (Firebase.apps.isEmpty) return;
    try {
      await _loadDismissedState();
      final info = await fetchRemoteVersionInfo();
      final packageInfo = await _getPackageInfo();
      final currentName = packageInfo.version;
      final currentCode = int.tryParse(packageInfo.buildNumber) ?? 0;

      if (info == null) {
        hasUpdateNotifier.value = false;
        latestUpdateDataNotifier.value = null;
        if (showNoUpdateToast && context.mounted) {
          _showSnackBar(context, 'നിലവിൽ അപ്ഡേറ്റുകൾ ലഭ്യമല്ല.');
        }
        return;
      }

      final isNewer = AppVersionInfo.isVersionNewer(
        remoteVersionName: info.versionName,
        remoteVersionCode: info.versionCode,
        currentVersionName: currentName,
        currentVersionCode: currentCode,
      );

      if (isNewer) {
        latestUpdateDataNotifier.value = info.toMap();

        final isDismissed = !info.forceUpdate &&
            ((info.versionCode > 0 && info.versionCode == _dismissedVersionCode) ||
                (info.versionName.isNotEmpty && info.versionName == _dismissedVersionName));

        hasUpdateNotifier.value = !isDismissed;

        if (!forceCheck && isDismissed) {
          return;
        }

        if (context.mounted) {
          InAppUpdateSheet.showUpdateSheet(
            context,
            versionInfo: info,
            currentVersion: currentName,
            onDismiss: (code, name) {
              markVersionDismissed(code, name);
            },
          );
        }
      } else {
        hasUpdateNotifier.value = false;
        latestUpdateDataNotifier.value = null;
        if (showNoUpdateToast && context.mounted) {
          _showSnackBar(context, 'നിങ്ങൾ ഏറ്റവും പുതിയ പതിപ്പാണ് ഉപയോഗിക്കുന്നത് (v$currentName).');
        }
      }
    } catch (e) {
      debugPrint('InAppUpdateService: checkForUpdates error: $e');
    }
  }

  void showUpdateDialogFromSettings(BuildContext context) {
    checkForUpdates(context, forceCheck: true, showNoUpdateToast: true);
  }

  void showTelegramStyleUpdateSheet(
    BuildContext context, {
    required String latestVersion,
    required String currentVersion,
    required String apkUrl,
    required String releaseNotes,
    int? versionCode,
  }) {
    final info = AppVersionInfo(
      versionName: latestVersion,
      versionCode: versionCode ?? 0,
      apkUrl: apkUrl,
      releaseNotes: releaseNotes,
      forceUpdate: false,
    );

    InAppUpdateSheet.showUpdateSheet(
      context,
      versionInfo: info,
      currentVersion: currentVersion,
      onDismiss: (code, name) {
        _dismissedVersionCode = code;
        _dismissedVersionName = name;
      },
    );
  }

  void showTelegramStyleFloatingBanner(
    BuildContext context, {
    required String latestVersion,
    required String apkUrl,
    required String releaseNotes,
    int? versionCode,
  }) {
    final primaryColor = Theme.of(context).primaryColor;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        elevation: 6,
        backgroundColor: const Color(0xFF1E232A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        duration: const Duration(seconds: 15),
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.system_update_rounded,
                color: primaryColor,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'പുതിയ അപ്ഡേറ്റ് ലഭ്യമാണ്',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                    ),
                  ),
                  Text(
                    releaseNotes,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () {
                if (versionCode != null) {
                  _dismissedVersionCode = versionCode;
                }
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  'പിന്നീട്',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            ElevatedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                showTelegramStyleUpdateSheet(
                  context,
                  latestVersion: latestVersion,
                  currentVersion: '',
                  apkUrl: apkUrl,
                  releaseNotes: releaseNotes,
                  versionCode: versionCode,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'ഇൻസ്റ്റാൾ ചെയ്യുക',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<AppVersionInfo?> fetchRemoteVersionInfo() async {
    return RemoteUpdateResolver.fetchActiveVersionInfo();
  }

  Future<PackageInfo> _getPackageInfo() async {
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

  void _showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
