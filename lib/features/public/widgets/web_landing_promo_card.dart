import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/localization/app_lang.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/script_purity.dart';
import '../models/public_site_config.dart';

/// Live YouTube promo video card synced from `site_config/public_settings`.
class WebLandingPromoCard extends StatelessWidget {
  final PublicSiteConfig config;
  const WebLandingPromoCard({super.key, required this.config});

  Future<void> _openVideo(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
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
    final videoId = PublicSiteConfig.extractYouTubeId(config.youtubeUrl);
    if (videoId == null && config.youtubeUrl.isEmpty) {
      return const SizedBox.shrink();
    }
    final targetUrl = config.youtubeUrl.startsWith('http')
        ? config.youtubeUrl
        : 'https://www.youtube.com/watch?v=$videoId';
    final lang = resolveAppLang(context);
    final fallbackTitle = AppStrings.of(context, 'watchPromoVideo');
    final title = config.youtubeTitle.isNotEmpty
        ? enforceScriptPurity(config.youtubeTitle, lang, fallback: fallbackTitle)
        : fallbackTitle;

    return Card(
      elevation: 2,
      color: const Color(0xFF0F1E36),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openVideo(context, targetUrl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (videoId != null)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      'https://img.youtube.com/vi/$videoId/hqdefault.jpg',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(color: const Color(0xFF1E293B)),
                    ),
                    const Center(
                      child: CircleAvatar(
                        radius: 26,
                        backgroundColor: Colors.black54,
                        child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 34),
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
