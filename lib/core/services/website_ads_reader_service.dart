import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Read-only custom Photo/Video advertisement model managed by Admin
/// (used by the Main App notice banners and public website, separate from AdMob).
class AdminWebsiteAd {
  final String id;
  final String title;
  final String description;
  final String mediaType; // 'photo' | 'video'
  final String mediaUrl;
  final String redirectUrl;
  final String ctaText;
  final String sponsorName;
  final bool isActive;
  final bool showOnWebsite;
  final bool showInAppNotice;
  final String createdAtIso;
  final String createdBy;

  const AdminWebsiteAd({
    required this.id,
    required this.title,
    this.description = '',
    required this.mediaType,
    required this.mediaUrl,
    this.redirectUrl = '',
    this.ctaText = 'കൂടുതൽ അറിയുക',
    this.sponsorName = 'PCM WAYANAD / Kurichiyar Matrimony',
    this.isActive = true,
    this.showOnWebsite = true,
    this.showInAppNotice = true,
    this.createdAtIso = '',
    this.createdBy = '',
  });

  bool get isVideo => mediaType.toLowerCase() == 'video';

  AdminWebsiteAd copyWith({
    bool? isActive,
    bool? showOnWebsite,
    bool? showInAppNotice,
  }) {
    return AdminWebsiteAd(
      id: id,
      title: title,
      description: description,
      mediaType: mediaType,
      mediaUrl: mediaUrl,
      redirectUrl: redirectUrl,
      ctaText: ctaText,
      sponsorName: sponsorName,
      isActive: isActive ?? this.isActive,
      showOnWebsite: showOnWebsite ?? this.showOnWebsite,
      showInAppNotice: showInAppNotice ?? this.showInAppNotice,
      createdAtIso: createdAtIso,
      createdBy: createdBy,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'media_type': isVideo ? 'video' : 'photo',
      'media_url': mediaUrl,
      'image_url': isVideo ? '' : mediaUrl,
      'video_url': isVideo ? mediaUrl : '',
      'redirect_url': redirectUrl,
      'cta_text': ctaText,
      'sponsor_name': sponsorName,
      'is_active': isActive,
      'show_on_website': showOnWebsite,
      'show_in_app_notice': showInAppNotice,
      'created_at_iso': createdAtIso,
      'created_by': createdBy,
    };
  }

  factory AdminWebsiteAd.fromMap(Map<String, dynamic> data, {String? docId}) {
    final videoUrl = (data['video_url'] ?? '').toString().trim();
    final imageUrl = (data['image_url'] ?? '').toString().trim();
    final rawMediaUrl = (data['media_url'] ?? '').toString().trim();
    final rawType = (data['media_type'] ?? data['type'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    final resolvedUrl = rawMediaUrl.isNotEmpty
        ? rawMediaUrl
        : (rawType == 'video'
            ? (videoUrl.isNotEmpty ? videoUrl : imageUrl)
            : (imageUrl.isNotEmpty ? imageUrl : videoUrl));

    final isVideoResolved = rawType == 'video' ||
        (rawType.isEmpty &&
            (videoUrl.isNotEmpty || _looksLikeVideoUrl(resolvedUrl)));

    return AdminWebsiteAd(
      id: (docId ?? data['id'] ?? 'ad_${resolvedUrl.hashCode}').toString(),
      title: (data['title'] ?? 'പ്രത്യേക അറിയിപ്പ്').toString().trim(),
      description: (data['description'] ?? '').toString().trim(),
      mediaType: isVideoResolved ? 'video' : 'photo',
      mediaUrl: resolvedUrl,
      redirectUrl: (data['redirect_url'] ?? '').toString().trim(),
      ctaText: (data['cta_text'] ?? 'കൂടുതൽ അറിയുക').toString().trim(),
      sponsorName: (data['sponsor_name'] ?? 'Kurichiyar Matrimony')
          .toString()
          .trim(),
      isActive: data['is_active'] != false,
      showOnWebsite: data['show_on_website'] != false,
      showInAppNotice: data['show_in_app_notice'] != false,
      createdAtIso: (data['created_at_iso'] ?? '').toString().trim(),
      createdBy: (data['created_by'] ?? '').toString().trim(),
    );
  }

  static bool _looksLikeVideoUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('.mp4') ||
        lower.contains('.webm') ||
        lower.contains('.mov') ||
        lower.contains('.m4v');
  }
}

/// Slim read-only loader for custom website/app ads (no admin write dependencies).
class WebsiteAdsReaderService {
  static final WebsiteAdsReaderService instance = WebsiteAdsReaderService._();
  WebsiteAdsReaderService._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  Future<List<AdminWebsiteAd>> loadAds({bool activeOnly = false}) async {
    if (Firebase.apps.isEmpty) return const [];

    final merged = <AdminWebsiteAd>[];
    final seenUrls = <String>{};

    try {
      final doc = await _db
          .collection('app_config')
          .doc('website_ads')
          .get(const GetOptions(source: Source.serverAndCache));
      final rawList = doc.data()?['ads'];
      if (rawList is Iterable) {
        for (final item in rawList) {
          if (item is! Map) continue;
          final ad = AdminWebsiteAd.fromMap(Map<String, dynamic>.from(item));
          if (ad.mediaUrl.isEmpty) continue;
          if (activeOnly && !ad.isActive) continue;
          if (seenUrls.add(ad.mediaUrl)) {
            merged.add(ad);
          }
        }
      }
    } catch (e) {
      debugPrint('WebsiteAdsReaderService app_config read notice: $e');
    }

    try {
      Query<Map<String, dynamic>> query = _db.collection('admin_custom_ads');
      if (activeOnly) {
        query = query.where('is_active', isEqualTo: true);
      }
      final snap = await query.limit(20).get();
      for (final d in snap.docs) {
        final ad = AdminWebsiteAd.fromMap(d.data(), docId: d.id);
        if (ad.mediaUrl.isEmpty) continue;
        if (activeOnly && !ad.isActive) continue;
        if (seenUrls.add(ad.mediaUrl)) {
          merged.add(ad);
        }
      }
    } catch (_) {
      // Optional legacy collection may be absent or restricted
    }

    return merged;
  }
}
