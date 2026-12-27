import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../../core/localization/app_lang.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/script_purity.dart';
import '../models/public_site_config.dart';
import 'youtube_ad_frame.dart';

/// Inline live Firestore `site_ads` feed (ads + YouTube promos) via `snapshots()`.
class InlineSiteAdsFeed extends StatelessWidget {
  const InlineSiteAdsFeed({super.key});

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty) return const SizedBox.shrink();
    final lang = resolveAppLang(context);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('site_ads')
          .where('is_active', isEqualTo: true)
          .snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? const [];
        if (docs.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final doc in docs) _buildAdCard(context, doc.data(), lang),
          ],
        );
      },
    );
  }

  Widget _buildAdCard(BuildContext context, Map<String, dynamic> data, AppLang lang) {
    final fallback = AppStrings.of(context, 'appTitle');
    final title = enforceScriptPurity((data['title'] ?? '').toString(), lang, fallback: fallback);
    final desc = (data['description'] ?? '').toString().trim();
    final ytUrl = (data['youtube_url'] ?? '').toString().trim();
    final ytId = PublicSiteConfig.extractYouTubeId(ytUrl);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: const Color(0xFFF8F4EC),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFD4AF6A))),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (ytId != null)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: YoutubeAdFrame(videoId: ytId),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Color(0xFF0A1628))),
              if (desc.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(enforceScriptPurity(desc, lang, fallback: ''), style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E293B))),
              ],
            ]),
          ),
        ]),
    );
  }
}
