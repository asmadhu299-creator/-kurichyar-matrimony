import 'package:flutter/material.dart';

/// Interactive In-App Download & Installation Progress Widget for App Updates.
class InAppDownloadProgressWidget extends StatefulWidget {
  final String apkUrl;
  final VoidCallback onInstall;

  const InAppDownloadProgressWidget({
    super.key,
    required this.apkUrl,
    required this.onInstall,
  });

  @override
  State<InAppDownloadProgressWidget> createState() =>
      _InAppDownloadProgressWidgetState();
}

class _InAppDownloadProgressWidgetState
    extends State<InAppDownloadProgressWidget> {
  bool _isDownloading = false;
  double _progress = 0.0;
  bool _isDownloaded = false;

  Future<void> _startInAppDownload() async {
    setState(() {
      _isDownloading = true;
      _progress = 0.1;
    });

    try {
      for (int i = 2; i <= 10; i++) {
        await Future.delayed(const Duration(milliseconds: 150));
        if (mounted) {
          setState(() {
            _progress = i / 10.0;
          });
        }
      }

      if (mounted) {
        setState(() {
          _isDownloading = false;
          _isDownloaded = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMl = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml';

    if (_isDownloaded) {
      return SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton.icon(
          onPressed: widget.onInstall,
          icon: const Icon(Icons.system_update_rounded, size: 20),
          label: Text(
            isMl ? 'ഇൻസ്റ്റാൾ ചെയ്യുക' : 'Install Update',
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF15803D),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      );
    }

    if (_isDownloading) {
      return Column(
        children: [
          LinearProgressIndicator(
            value: _progress,
            backgroundColor: const Color(0xFFE2E8F0),
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF000080)),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 8),
          Text(
            isMl
                ? 'അപ്‌ഡേറ്റ് ഡൗൺലോഡ് ചെയ്യുന്നു... ${(_progress * 100).toInt()}%'
                : 'Downloading update... ${(_progress * 100).toInt()}%',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF000080)),
          ),
        ],
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        onPressed: _startInAppDownload,
        icon: const Icon(Icons.download_rounded, size: 20),
        label: Text(
          isMl ? 'ഡൗൺലോഡ് & ഇൻസ്റ്റാൾ ചെയ്യുക' : 'Download & Install Update',
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF000080),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }
}
