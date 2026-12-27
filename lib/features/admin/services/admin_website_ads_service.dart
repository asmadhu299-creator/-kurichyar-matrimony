import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../../../core/services/website_ads_reader_service.dart';
import 'cloud_storage_apk_service.dart';

export '../../../core/services/website_ads_reader_service.dart'
    show AdminWebsiteAd, WebsiteAdsReaderService;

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

  Future<List<AdminWebsiteAd>> loadAds({bool activeOnly = false}) =>
      WebsiteAdsReaderService.instance.loadAds(activeOnly: activeOnly);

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
