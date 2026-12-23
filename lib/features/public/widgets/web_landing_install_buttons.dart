import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/localization/app_strings.dart';
import '../models/public_site_config.dart';

/// Real-time APK / Play Store install buttons synced from Firestore.
class WebLandingInstallButtons extends StatelessWidget {
  final PublicSiteConfig config;
  const WebLandingInstallButtons({super.key, required this.config});

  Future<void> _openUrl(BuildContext context, String raw) async {
    final uri = Uri.tryParse(raw.trim());
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.of(context, 'linkOpenFailed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasApk = config.apkUrl.isNotEmpty;
    final hasPlay = config.playStoreUrl.isNotEmpty;
    if (!hasApk && !hasPlay) {
      return Text(
        AppStrings.of(context, 'noInstallLinksYet'),
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white70, fontSize: 12.5),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasApk)
          ElevatedButton.icon(
            onPressed: () => _openUrl(context, config.apkUrl),
            icon: const Icon(Icons.android_rounded),
            label: Text(AppStrings.of(context, 'downloadAndroidApp'), maxLines: 1, overflow: TextOverflow.ellipsis),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        if (hasApk && hasPlay) const SizedBox(height: 10),
        if (hasPlay)
          OutlinedButton.icon(
            onPressed: () => _openUrl(context, config.playStoreUrl),
            icon: const Icon(Icons.shop_rounded),
            label: Text(AppStrings.of(context, 'openPlayStore'), maxLines: 1, overflow: TextOverflow.ellipsis),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white54),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
      ],
    );
  }
}
