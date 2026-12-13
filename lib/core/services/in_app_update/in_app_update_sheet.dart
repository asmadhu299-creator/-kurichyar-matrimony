import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'in_app_download_progress_widget.dart';
import 'in_app_update_models.dart';

/// Shows non-blocking Telegram-style bottom sheet or forced update dialog for App Updates.
class InAppUpdateSheet {
  static Future<void> launchUpdateUrl(String url) async {
    final target = url.isNotEmpty ? url : AppVersionInfo.defaultStoreUrl;
    try {
      final uri = Uri.parse(target);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        debugPrint('InAppUpdateSheet: Could not launch $target');
      }
    } catch (e) {
      debugPrint('InAppUpdateSheet: URL launch error: $e');
    }
  }

  static void showUpdateSheet(
    BuildContext context, {
    required AppVersionInfo versionInfo,
    required String currentVersion,
    required void Function(int versionCode, String versionName) onDismiss,
  }) {
    final forceUpdate = versionInfo.forceUpdate;

    showModalBottomSheet(
      context: context,
      isDismissible: !forceUpdate,
      enableDrag: !forceUpdate,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final isDark = theme.brightness == Brightness.dark;
        final primaryColor = theme.primaryColor;
        final isMl = Localizations.localeOf(sheetContext).languageCode.toLowerCase() == 'ml';

        final remoteVerStr = versionInfo.versionName.isNotEmpty
            ? 'v${versionInfo.versionName}'
            : 'Build ${versionInfo.versionCode}';

        return PopScope(
          canPop: !forceUpdate,
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E232A) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom: MediaQuery.of(sheetContext).padding.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!forceUpdate)
                  Center(
                    child: Container(
                      width: 40,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [primaryColor, primaryColor.withValues(alpha: 0.75)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: primaryColor.withValues(alpha: 0.35),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.system_update_alt_rounded, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            forceUpdate
                                ? (isMl ? 'അത്യാവശ്യ അപ്ഡേറ്റ് നിർബന്ധമാണ്' : 'Mandatory Update Required')
                                : (isMl ? 'പുതിയ അപ്ഡേറ്റ് ലഭ്യമാണ്' : 'New Update Available'),
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: primaryColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  remoteVerStr,
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: primaryColor),
                                ),
                              ),
                              if (currentVersion.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    isMl ? 'നിലവിലെ പതിപ്പ്: v$currentVersion' : 'Installed: v$currentVersion',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: isDark ? Colors.white60 : Colors.black54),
                                  ),
                                ),
                              if (versionInfo.fileSize.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    versionInfo.fileSize,
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.amber),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF262C36) : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_awesome, size: 15, color: primaryColor),
                          const SizedBox(width: 6),
                          Text(
                            isMl ? 'പുതിയ സവിശേഷതകൾ' : 'What\'s New',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : Colors.grey.shade800),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        versionInfo.releaseNotes,
                        style: TextStyle(fontSize: 13, height: 1.45, color: isDark ? Colors.white70 : Colors.black87),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                InAppDownloadProgressWidget(
                  apkUrl: versionInfo.apkUrl,
                  versionCode: versionInfo.versionCode,
                  forceUpdate: forceUpdate,
                  onInstallSuccess: () {
                    onDismiss(versionInfo.versionCode, versionInfo.versionName);
                    if (sheetContext.mounted && !forceUpdate) {
                      Navigator.of(sheetContext).maybePop();
                    }
                  },
                ),
                if (!forceUpdate) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 42,
                    child: TextButton(
                      onPressed: () {
                        onDismiss(versionInfo.versionCode, versionInfo.versionName);
                        Navigator.of(sheetContext).pop();
                      },
                      child: Text(isMl ? 'പിന്നീട്' : 'Later'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
