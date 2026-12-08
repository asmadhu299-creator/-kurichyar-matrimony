import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'in_app_update/in_app_update_models.dart';
import 'in_app_update/in_app_update_sheet.dart';
import 'notification_manager.dart';

/// Centralized Realtime In-App Update Service
///
/// Listens to real-time `snapshots()` from `app_config/version_control` (and `version_info` / `app_updates/latest`)
/// updated from the Admin App (`D:\ADMIN APP`).
///
/// Compares against `package_info_plus` (`pubspec.yaml` version) and immediately updates real-time notifier state.
class InAppUpdateService {
  static final InAppUpdateService instance = InAppUpdateService._internal();
  InAppUpdateService._internal();

  static const String defaultStoreUrl = AppVersionInfo.defaultStoreUrl;

  /// Realtime ValueNotifiers for reactive UI updates across Settings & App Header
  static final ValueNotifier<bool> hasUpdateNotifier = ValueNotifier<bool>(false);
  static final ValueNotifier<Map<String, dynamic>?> latestUpdateDataNotifier =
      ValueNotifier<Map<String, dynamic>?>(null);

  StreamSubscription<DocumentSnapshot>? _versionControlSubscription;
  StreamSubscription<DocumentSnapshot>? _versionInfoSubscription;
  StreamSubscription<DocumentSnapshot>? _latestDocSubscription;

  int? _dismissedVersionCode;
  String? _dismissedVersionName;

  /// Initializes real-time Firestore listeners for `app_config/version_control`.
  void initRealtimeUpdateListener() async {
    if (Firebase.apps.isEmpty) return;
    try {
      final packageInfo = await _getPackageInfo();
      final currentCode = int.tryParse(packageInfo.buildNumber) ?? 1;
      final currentName = packageInfo.version;

      debugPrint(
        'InAppUpdateService: Realtime listener initialized -> Current App: v$currentName ($currentCode)',
      );

      dispose();

      // 1. Primary: collection 'app_config' -> doc 'version_control'
      try {
        _versionControlSubscription = FirebaseFirestore.instance
            .collection('app_config')
            .doc('version_control')
            .snapshots()
            .listen((docSnap) {
          if (docSnap.exists && docSnap.data() != null) {
            _processUpdateDoc(
              docSnap.data()!,
              currentVersionCode: currentCode,
              currentVersionName: currentName,
              source: 'app_config/version_control',
            );
          }
        }, onError: (e) {
          debugPrint('InAppUpdateService: version_control stream notice: $e');
        });
      } catch (e) {
        debugPrint('InAppUpdateService: version_control listener notice: $e');
      }

      // 2. Secondary fallback: collection 'app_config' -> doc 'version_info'
      try {
        _versionInfoSubscription = FirebaseFirestore.instance
            .collection('app_config')
            .doc('version_info')
            .snapshots()
            .listen((docSnap) {
          if (docSnap.exists && docSnap.data() != null) {
            _processUpdateDoc(
              docSnap.data()!,
              currentVersionCode: currentCode,
              currentVersionName: currentName,
              source: 'app_config/version_info',
            );
          }
        }, onError: (_) {});
      } catch (_) {}

      // 3. Fallback: collection 'app_updates' -> doc 'latest'
      try {
        _latestDocSubscription = FirebaseFirestore.instance
            .collection('app_updates')
            .doc('latest')
            .snapshots()
            .listen((docSnap) {
          if (docSnap.exists && docSnap.data() != null) {
            _processUpdateDoc(
              docSnap.data()!,
              currentVersionCode: currentCode,
              currentVersionName: currentName,
              source: 'app_updates/latest',
            );
          }
        }, onError: (_) {});
      } catch (_) {}
    } catch (e) {
      debugPrint('InAppUpdateService: initRealtimeUpdateListener failed: $e');
    }
  }

  void dispose() {
    _versionControlSubscription?.cancel();
    _versionInfoSubscription?.cancel();
    _latestDocSubscription?.cancel();
  }

  void _processUpdateDoc(
    Map<String, dynamic> data, {
    required int currentVersionCode,
    required String currentVersionName,
    required String source,
  }) {
    final info = AppVersionInfo.fromMap(data, source: source);

    final isNewer = AppVersionInfo.isVersionNewer(
      remoteVersionName: info.versionName,
      remoteVersionCode: info.versionCode,
      currentVersionName: currentVersionName,
      currentVersionCode: currentVersionCode,
    );

    debugPrint(
      'InAppUpdateService [$source]: Received -> v${info.versionName} (${info.versionCode}), '
      'ForceUpdate: ${info.forceUpdate}, IsNewer: $isNewer',
    );

    if (isNewer) {
      hasUpdateNotifier.value = true;
      latestUpdateDataNotifier.value = info.toMap();
    } else {
      hasUpdateNotifier.value = false;
    }
  }

  /// One-off manual check triggered from Settings or startup.
  Future<void> checkForUpdates(
    BuildContext context, {
    bool forceCheck = false,
    bool showNoUpdateToast = false,
  }) async {
    if (Firebase.apps.isEmpty) return;
    try {
      final info = await fetchRemoteVersionInfo();
      final packageInfo = await _getPackageInfo();
      final currentName = packageInfo.version;
      final currentCode = int.tryParse(packageInfo.buildNumber) ?? 0;

      if (info == null) {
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

      hasUpdateNotifier.value = isNewer;
      if (isNewer) {
        latestUpdateDataNotifier.value = info.toMap();

        if (!forceCheck &&
            (_dismissedVersionCode == info.versionCode ||
                _dismissedVersionName == info.versionName) &&
            !info.forceUpdate) {
          return;
        }

        await NotificationManager.showUpdateNotification(
          latestVersion: info.versionName.isNotEmpty ? info.versionName : 'v${info.versionCode}',
          apkUrl: info.apkUrl,
          releaseNotes: info.releaseNotes,
        );

        if (context.mounted) {
          InAppUpdateSheet.showUpdateSheet(
            context,
            versionInfo: info,
            currentVersion: currentName,
            onDismiss: (code, name) {
              _dismissedVersionCode = code;
              _dismissedVersionName = name;
            },
          );
        }
      } else if (showNoUpdateToast && context.mounted) {
        _showSnackBar(context, 'നിങ്ങൾ ഏറ്റവും പുതിയ പതിപ്പാണ് ഉപയോഗിക്കുന്നത് (v$currentName).');
      }
    } catch (e) {
      debugPrint('InAppUpdateService: checkForUpdates error: $e');
    }
  }

  void showUpdateDialogFromSettings(BuildContext context) {
    final updateData = latestUpdateDataNotifier.value;
    if (updateData != null && context.mounted) {
      final info = AppVersionInfo.fromMap(updateData);
      InAppUpdateSheet.showUpdateSheet(
        context,
        versionInfo: info,
        currentVersion: '',
        onDismiss: (code, name) {
          _dismissedVersionCode = code;
          _dismissedVersionName = name;
        },
      );
    } else {
      checkForUpdates(context, forceCheck: true, showNoUpdateToast: true);
    }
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
    if (Firebase.apps.isEmpty) return null;

    final docsToCheck = [
      {'col': 'app_config', 'doc': 'version_control'},
      {'col': 'app_config', 'doc': 'version_info'},
      {'col': 'app_updates', 'doc': 'latest'},
    ];

    for (final ref in docsToCheck) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection(ref['col']!)
            .doc(ref['doc']!)
            .get(const GetOptions(source: Source.serverAndCache));

        if (doc.exists && doc.data() != null) {
          return AppVersionInfo.fromMap(doc.data()!, source: '${ref['col']}/${ref['doc']}');
        }
      } catch (_) {}
    }
    return null;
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
