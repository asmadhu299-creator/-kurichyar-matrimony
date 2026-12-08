import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ota_update/ota_update.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:permission_handler/permission_handler.dart';

/// Interactive In-App Download & Installation Progress Widget for App Updates.
/// Performs direct in-app downloading and triggering of native Android APK installer via ota_update / Dio.
class InAppDownloadProgressWidget extends StatefulWidget {
  final String apkUrl;
  final int versionCode;
  final bool forceUpdate;
  final VoidCallback? onInstallSuccess;

  const InAppDownloadProgressWidget({
    super.key,
    required this.apkUrl,
    this.versionCode = 0,
    this.forceUpdate = false,
    this.onInstallSuccess,
  });

  @override
  State<InAppDownloadProgressWidget> createState() =>
      _InAppDownloadProgressWidgetState();
}

class _InAppDownloadProgressWidgetState
    extends State<InAppDownloadProgressWidget> {
  bool _isDownloading = false;
  double _progress = 0.0;
  String _statusText = '';
  String? _errorMessage;
  StreamSubscription<OtaEvent>? _otaSubscription;
  CancelToken? _dioCancelToken;

  @override
  void dispose() {
    _otaSubscription?.cancel();
    _dioCancelToken?.cancel();
    super.dispose();
  }

  bool _isValidApkUrl(String url) {
    final clean = url.trim().toLowerCase();
    if (clean.isEmpty) return false;
    if (!clean.startsWith('http://') && !clean.startsWith('https://')) {
      return false;
    }
    return true;
  }

  Future<void> _startInAppDownload() async {
    if (_isDownloading) return;

    final targetUrl = widget.apkUrl.trim();
    if (!_isValidApkUrl(targetUrl)) {
      setState(() {
        _isDownloading = false;
        _errorMessage = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml'
            ? 'അസാധുവായ അല്ലെങ്കിൽ ലഭ്യമല്ലാത്ത അപ്‌ഡേറ്റ് ലിങ്ക് (Missing or invalid APK URL).'
            : 'Missing or invalid APK download URL.';
      });
      return;
    }

    setState(() {
      _isDownloading = true;
      _progress = 0.01;
      _statusText = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml'
          ? 'ഡൗൺലോഡ് ആരംഭിക്കുന്നു...'
          : 'Preparing download...';
      _errorMessage = null;
    });

    try {
      // 1. Request install packages permission on Android
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final installStatus = await Permission.requestInstallPackages.status;
        if (!installStatus.isGranted) {
          await Permission.requestInstallPackages.request();
        }
      }

      final filename =
          'kurichiyar_matrimony_${widget.versionCode > 0 ? widget.versionCode : DateTime.now().millisecondsSinceEpoch}.apk';

      _otaSubscription = OtaUpdate()
          .execute(
            targetUrl,
            destinationFilename: filename,
          )
          .listen(
            (OtaEvent event) {
              if (!mounted) return;
              final isMl = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml';
              switch (event.status) {
                case OtaStatus.DOWNLOADING:
                  final parsedVal = double.tryParse(event.value ?? '0') ?? 0.0;
                  setState(() {
                    _progress = (parsedVal / 100.0).clamp(0.0, 1.0);
                    _statusText = isMl
                        ? 'അപ്‌ഡേറ്റ് ഡൗൺലോഡ് ചെയ്യുന്നു... ${(parsedVal).toInt()}%'
                        : 'Downloading update... ${(parsedVal).toInt()}%';
                  });
                  break;

                case OtaStatus.INSTALLING:
                  setState(() {
                    _progress = 1.0;
                    _statusText = isMl
                        ? 'ഇൻസ്റ്റാളേഷൻ ആരംഭിക്കുന്നു...'
                        : 'Starting installer...';
                  });
                  widget.onInstallSuccess?.call();
                  break;

                case OtaStatus.ALREADY_RUNNING_ERROR:
                  setState(() {
                    _statusText = isMl
                        ? 'ഡൗൺലോഡ് ഇതിനകം പ്രവർത്തിക്കുന്നുണ്ട്...'
                        : 'Download already running...';
                  });
                  break;

                case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
                case OtaStatus.INTERNAL_ERROR:
                case OtaStatus.DOWNLOAD_ERROR:
                case OtaStatus.CHECKSUM_ERROR:
                default:
                  debugPrint('OTA Update status ${event.status}, attempting fallback download.');
                  _fallbackDownloadWithDio(targetUrl);
                  break;
              }
            },
            onError: (err) {
              debugPrint('OTA Stream Error: $err, attempting fallback download.');
              _fallbackDownloadWithDio(targetUrl);
            },
          );
    } catch (e) {
      debugPrint('OTA execution exception: $e, attempting fallback download.');
      _fallbackDownloadWithDio(targetUrl);
    }
  }

  /// Reliable in-app fallback using Dio + OpenFilex if OTA Update encounters environment limitations
  Future<void> _fallbackDownloadWithDio(String url) async {
    _otaSubscription?.cancel();
    _otaSubscription = null;

    final isMl = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml';

    try {
      if (mounted) {
        setState(() {
          _statusText = isMl
              ? 'നേരിട്ട് ഡൗൺലോഡ് ചെയ്യുന്നു...'
              : 'Direct downloading...';
        });
      }

      final dir = await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
      final savePath =
          '${dir.path}/kurichiyar_matrimony_${widget.versionCode > 0 ? widget.versionCode : DateTime.now().millisecondsSinceEpoch}.apk';

      _dioCancelToken = CancelToken();
      final dio = Dio();

      await dio.download(
        url,
        savePath,
        cancelToken: _dioCancelToken,
        onReceiveProgress: (received, total) {
          if (total > 0 && mounted) {
            setState(() {
              _progress = (received / total).clamp(0.0, 1.0);
              _statusText = isMl
                  ? 'അപ്‌ഡേറ്റ് ഡൗൺലോഡ് ചെയ്യുന്നു... ${(_progress * 100).toInt()}%'
                  : 'Downloading update... ${(_progress * 100).toInt()}%';
            });
          }
        },
      );

      if (mounted) {
        setState(() {
          _progress = 1.0;
          _statusText = isMl
              ? 'ഇൻസ്റ്റാളർ തുറക്കുന്നു...'
              : 'Opening installer...';
        });
      }

      final result = await OpenFilex.open(savePath);
      debugPrint('OpenFilex install result: ${result.type} - ${result.message}');

      if (result.type == ResultType.done) {
        widget.onInstallSuccess?.call();
      } else if (mounted) {
        setState(() {
          _isDownloading = false;
          _errorMessage = isMl
              ? 'ഇൻസ്റ്റാളേഷൻ ആരംഭിക്കാൻ കഴിഞ്ഞില്ല. നെറ്റ്‌വർക്ക് പരിശോധിച്ച് വീണ്ടും ശ്രമിക്കുക.'
              : 'Could not launch installer. Please check connection and try again.';
        });
      }
    } catch (e) {
      debugPrint('Fallback Dio download failed: $e');
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _errorMessage = isMl
              ? 'ഡൗൺലോഡ് പരാജയപ്പെട്ടു. ദയവായി നെറ്റ്‌വർക്ക് കണക്ഷൻ പരിശോധിച്ച് വീണ്ടും ശ്രമിക്കുക.'
              : 'Download failed. Please check network connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMl = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.red, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.red.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        if (_isDownloading) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        _statusText,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(_progress * 100).toInt()}%',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF000080),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _progress > 0 ? _progress : null,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF000080)),
                    minHeight: 8,
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _startInAppDownload,
              icon: const Icon(Icons.system_update_rounded, size: 20),
              label: Text(
                _errorMessage != null
                    ? (isMl ? 'വീണ്ടും ശ്രമിക്കുക (Retry)' : 'Retry Download')
                    : (isMl ? 'ഇൻസ്റ്റാൾ ചെയ്യുക' : 'Install Update'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF000080),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 2,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
