import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

/// Real-time Firestore model for `site_config/public_settings`.
class PublicSiteConfig {
  final String apkUrl;
  final String playStoreUrl;
  final String youtubeUrl;
  final String youtubeTitle;
  final bool registerOnly;

  const PublicSiteConfig({
    this.apkUrl = '',
    this.playStoreUrl = '',
    this.youtubeUrl = '',
    this.youtubeTitle = '',
    this.registerOnly = true,
  });

  static DocumentReference<Map<String, dynamic>>? get docRef {
    try {
      if (Firebase.apps.isNotEmpty) {
        return FirebaseFirestore.instance
            .collection('site_config')
            .doc('public_settings');
      }
    } catch (_) {}
    return null;
  }

  static Stream<PublicSiteConfig> watch() {
    final ref = docRef;
    if (ref == null) return Stream.value(const PublicSiteConfig());
    return ref.snapshots().map((snap) => PublicSiteConfig.fromMap(snap.data()));
  }

  factory PublicSiteConfig.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const PublicSiteConfig();
    return PublicSiteConfig(
      apkUrl: (map['apkUrl'] ?? map['apk_url'] ?? '').toString().trim(),
      playStoreUrl:
          (map['playStoreUrl'] ?? map['play_store_url'] ?? '').toString().trim(),
      youtubeUrl:
          (map['youtubeUrl'] ?? map['youtube_url'] ?? '').toString().trim(),
      youtubeTitle:
          (map['youtubeTitle'] ?? map['youtube_title'] ?? '').toString().trim(),
      registerOnly: (map['registerOnly'] ?? map['register_only'] ?? true) == true,
    );
  }

  Map<String, dynamic> toMap() {
    final apk = apkUrl.trim();
    final play = playStoreUrl.trim();
    final ytUrl = youtubeUrl.trim();
    final ytTitle = youtubeTitle.trim();
    final ytId = extractYouTubeId(ytUrl) ?? '';
    return {
      'apkUrl': apk,
      'apk_url': apk,
      'playStoreUrl': play,
      'play_store_url': play,
      'youtubeUrl': ytUrl,
      'youtube_url': ytUrl,
      'youtubeTitle': ytTitle,
      'youtube_title': ytTitle,
      'youtube_video_id': ytId,
      'registerOnly': registerOnly,
      'register_only': registerOnly,
      'updated_at': FieldValue.serverTimestamp(),
    };
  }

  static String? extractYouTubeId(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    if (RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(value)) return value;
    final match = RegExp(
      r'(?:v=|youtu\.be/|shorts/|embed/)([A-Za-z0-9_-]{11})',
    ).firstMatch(value);
    return match?.group(1);
  }
}
