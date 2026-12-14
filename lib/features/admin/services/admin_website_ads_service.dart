import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'cloud_storage_apk_service.dart';

/// Represents a custom Photo or Video advertisement managed by Admin
/// (used on the public website `kurichiyarmatrimony.app` and notice banners,
/// separate from mobile AdMob).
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

class AdminWebsiteAdActionResult {
  final bool success;
  final String message;
  final List<String> warnings;

  const AdminWebsiteAdActionResult({
    required this.success,
    required this.message,
    this.warnings = const [],
  });
}

/// Manages custom Admin Photo Ads and Video Ads under `app_config/website_ads`
/// (public read + admin write) with best-effort sync to `admin_custom_ads`
/// and automatic storage cleanup upon deletion.
class AdminWebsiteAdsService {
  static final AdminWebsiteAdsService instance = AdminWebsiteAdsService._();
  AdminWebsiteAdsService._();

  static const int _maxAds = 20;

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
      debugPrint('AdminWebsiteAdsService app_config read notice: $e');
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

  Future<AdminWebsiteAdActionResult> publishAd({
    required String title,
    String description = '',
    required String mediaType,
    required String mediaUrl,
    String redirectUrl = '',
    String ctaText = 'കൂടുതൽ അറിയുക',
    String sponsorName = 'PCM WAYANAD / Kurichiyar Matrimony',
    bool showOnWebsite = true,
    bool showInAppNotice = true,
  }) async {
    if (Firebase.apps.isEmpty) {
      return const AdminWebsiteAdActionResult(
        success: false,
        message: 'Firebase സജ്ജമല്ല.',
      );
    }

    final cleanUrl = mediaUrl.trim();
    if (cleanUrl.isEmpty) {
      return const AdminWebsiteAdActionResult(
        success: false,
        message: 'ദയവായി ഫോട്ടോ അല്ലെങ്കിൽ വീഡിയോ അപ്‌ലോഡ് ചെയ്യുകയോ URL നൽകുകയോ ചെയ്യുക.',
      );
    }

    final user = FirebaseAuth.instance.currentUser;
    final cleanTitle =
        title.trim().isNotEmpty ? title.trim() : 'പ്രത്യേക അറിയിപ്പ്';
    final nowIso = DateTime.now().toIso8601String();
    final ad = AdminWebsiteAd(
      id: 'ad_${DateTime.now().millisecondsSinceEpoch}',
      title: cleanTitle,
      description: description.trim(),
      mediaType: mediaType.trim().toLowerCase() == 'video' ? 'video' : 'photo',
      mediaUrl: cleanUrl,
      redirectUrl: redirectUrl.trim(),
      ctaText:
          ctaText.trim().isNotEmpty ? ctaText.trim() : 'കൂടുതൽ അറിയുക',
      sponsorName: sponsorName.trim().isNotEmpty
          ? sponsorName.trim()
          : 'Kurichiyar Matrimony',
      isActive: true,
      showOnWebsite: showOnWebsite,
      showInAppNotice: showInAppNotice,
      createdAtIso: nowIso,
      createdBy: user?.email ?? user?.uid ?? 'admin',
    );

    final warnings = <String>[];

    try {
      final ref = _db.collection('app_config').doc('website_ads');
      final existing = await ref.get();
      final existingAds = <Map<String, dynamic>>[];
      final raw = existing.data()?['ads'];
      if (raw is Iterable) {
        for (final item in raw) {
          if (item is Map) {
            existingAds.add(Map<String, dynamic>.from(item));
          }
        }
      }

      final updatedList = <Map<String, dynamic>>[
        ad.toMap(),
        ...existingAds.where((e) => (e['id'] ?? '') != ad.id),
      ].take(_maxAds).toList();

      await ref.set({
        'ads': updatedList,
        'active_count': updatedList.where((e) => e['is_active'] != false).length,
        'updated_at_iso': nowIso,
        'updated_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      return AdminWebsiteAdActionResult(
        success: false,
        message: 'പരസ്യം സേവ് ചെയ്യുന്നതിൽ പിശക്: $e',
      );
    }

    // Best-effort sync to legacy `admin_custom_ads` collection
    try {
      await _db.collection('admin_custom_ads').doc(ad.id).set({
        ...ad.toMap(),
        'updated_at': FieldValue.serverTimestamp(),
      });
    } catch (_) {}

    // Best-effort sync to Supabase `admin_custom_ads` if configured
    final sbWarn = await _syncSupabaseAd(ad);
    if (sbWarn != null) warnings.add(sbWarn);

    return AdminWebsiteAdActionResult(
      success: true,
      message: '${ad.isVideo ? "വീഡിയോ" : "ഫോട്ടോ"} പരസ്യം വെബ്സൈറ്റിൽ ലൈവ് ആക്കി.',
      warnings: warnings,
    );
  }

  Future<AdminWebsiteAdActionResult> toggleAdActive(
    AdminWebsiteAd ad,
    bool active,
  ) async {
    if (Firebase.apps.isEmpty) {
      return const AdminWebsiteAdActionResult(
        success: false,
        message: 'Firebase സജ്ജമല്ല.',
      );
    }
    try {
      final ref = _db.collection('app_config').doc('website_ads');
      final existing = await ref.get();
      final raw = existing.data()?['ads'];
      final updated = <Map<String, dynamic>>[];
      if (raw is Iterable) {
        for (final item in raw) {
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          if ((map['id'] ?? '').toString() == ad.id) {
            map['is_active'] = active;
          }
          updated.add(map);
        }
      }
      await ref.set({
        'ads': updated,
        'active_count': updated.where((e) => e['is_active'] != false).length,
        'updated_at_iso': DateTime.now().toIso8601String(),
        'updated_at': FieldValue.serverTimestamp(),
      });
      try {
        await _db.collection('admin_custom_ads').doc(ad.id).update({
          'is_active': active,
        });
      } catch (_) {}
      return AdminWebsiteAdActionResult(
        success: true,
        message: active ? 'പരസ്യം സജീവമാക്കി.' : 'പരസ്യം താൽക്കാലികമായി നിർത്തി.',
      );
    } catch (e) {
      return AdminWebsiteAdActionResult(
        success: false,
        message: 'മാറ്റം സേവ് ചെയ്യാനായില്ല: $e',
      );
    }
  }

  Future<AdminWebsiteAdActionResult> deleteAd(AdminWebsiteAd ad) async {
    if (Firebase.apps.isEmpty) {
      return const AdminWebsiteAdActionResult(
        success: false,
        message: 'Firebase സജ്ജമല്ല.',
      );
    }

    final warnings = <String>[];
    try {
      final ref = _db.collection('app_config').doc('website_ads');
      final existing = await ref.get();
      final raw = existing.data()?['ads'];
      final remaining = <Map<String, dynamic>>[];
      if (raw is Iterable) {
        for (final item in raw) {
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          final sameId = (map['id'] ?? '').toString() == ad.id;
          final sameUrl = (map['media_url'] ?? '').toString().trim() == ad.mediaUrl;
          if (!sameId && !sameUrl) {
            remaining.add(map);
          }
        }
      }
      await ref.set({
        'ads': remaining,
        'active_count': remaining.where((e) => e['is_active'] != false).length,
        'updated_at_iso': DateTime.now().toIso8601String(),
        'updated_at': FieldValue.serverTimestamp(),
      });

      try {
        await _db.collection('admin_custom_ads').doc(ad.id).delete();
      } catch (_) {}

      final deleteRes = await CloudStorageApkService.deleteFileByUrl(ad.mediaUrl);
      if (deleteRes.warning != null && deleteRes.warning!.isNotEmpty) {
        warnings.add(deleteRes.warning!);
      }

      return AdminWebsiteAdActionResult(
        success: true,
        message: 'പരസ്യം നീക്കം ചെയ്തു.',
        warnings: warnings,
      );
    } catch (e) {
      return AdminWebsiteAdActionResult(
        success: false,
        message: 'പരസ്യം നീക്കം ചെയ്യുന്നതിൽ പിശക്: $e',
      );
    }
  }

  Future<String?> _syncSupabaseAd(AdminWebsiteAd ad) async {
    if (!dotenv.isInitialized) return null;
    final url = (dotenv.env['SUPABASE_URL'] ?? '').trim();
    final key = (dotenv.env['SUPABASE_ANON_KEY'] ?? '').trim();
    if (url.isEmpty || key.isEmpty) return null;
    final cleanBase = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
    try {
      await http
          .post(
            Uri.parse('$cleanBase/rest/v1/admin_custom_ads'),
            headers: {
              'apikey': key,
              'Authorization': 'Bearer $key',
              'Content-Type': 'application/json',
              'Prefer': 'return=minimal',
            },
            body: jsonEncode({
              'title': ad.title,
              'image_url': ad.isVideo ? null : ad.mediaUrl,
              'video_url': ad.isVideo ? ad.mediaUrl : null,
              'redirect_url': ad.redirectUrl.isNotEmpty ? ad.redirectUrl : null,
              'is_active': ad.isActive,
            }),
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
    return null;
  }
}
