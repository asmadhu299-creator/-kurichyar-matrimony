import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

/// Storage provider classification detected from an APK download URL.
enum ApkStorageProvider {
  firebaseStorage,
  supabaseStorage,
  external,
  none,
}

/// Outcome for deleting an APK artifact from cloud storage.
class CloudApkDeleteResult {
  final ApkStorageProvider provider;
  final String url;
  final bool deleted;
  final bool attempted;
  final String? warning;

  const CloudApkDeleteResult({
    required this.provider,
    required this.url,
    required this.deleted,
    required this.attempted,
    this.warning,
  });

  String get providerLabel {
    switch (provider) {
      case ApkStorageProvider.firebaseStorage:
        return 'Firebase Storage';
      case ApkStorageProvider.supabaseStorage:
        return 'Supabase Storage';
      case ApkStorageProvider.external:
        return 'External URL';
      case ApkStorageProvider.none:
        return 'No URL';
    }
  }
}

/// Summary of deleting one or more previous/target APK files from cloud storage.
class CloudApkBatchDeleteSummary {
  final int deletedCount;
  final int attemptedCount;
  final List<String> warnings;

  const CloudApkBatchDeleteSummary({
    required this.deletedCount,
    required this.attemptedCount,
    required this.warnings,
  });
}

/// Deletes APK files hosted on Firebase Storage or Supabase Storage using their
/// download URLs so deleted or superseded updates leave no orphaned APKs behind.
class CloudStorageApkService {
  static ApkStorageProvider detectProvider(String rawUrl) {
    final clean = rawUrl.trim();
    if (clean.isEmpty) return ApkStorageProvider.none;
    if (clean.toLowerCase().startsWith('gs://')) {
      return ApkStorageProvider.firebaseStorage;
    }

    final uri = Uri.tryParse(clean);
    if (uri == null || !uri.hasScheme) return ApkStorageProvider.none;

    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();

    if (host.contains('firebasestorage.googleapis.com') ||
        host.endsWith('.firebasestorage.app')) {
      return ApkStorageProvider.firebaseStorage;
    }

    if (host.endsWith('.supabase.co') && path.contains('/storage/v1/object/')) {
      return ApkStorageProvider.supabaseStorage;
    }
    if (path.contains('/storage/v1/object/')) {
      return ApkStorageProvider.supabaseStorage;
    }

    return ApkStorageProvider.external;
  }

  static Future<CloudApkBatchDeleteSummary> deleteMultipleApks(
    Iterable<String> rawUrls, {
    Set<String> excludeUrls = const {},
  }) async {
    final normalizedExcludes = excludeUrls
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();

    final uniqueTargets = rawUrls
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && !normalizedExcludes.contains(e))
        .toSet();

    int deletedCount = 0;
    int attemptedCount = 0;
    final warnings = <String>[];

    for (final url in uniqueTargets) {
      final res = await deleteApkByUrl(url);
      if (res.attempted) attemptedCount++;
      if (res.deleted) deletedCount++;
      if (res.warning != null && res.warning!.isNotEmpty) {
        warnings.add(res.warning!);
      }
    }

    return CloudApkBatchDeleteSummary(
      deletedCount: deletedCount,
      attemptedCount: attemptedCount,
      warnings: warnings,
    );
  }

  static Future<CloudApkDeleteResult> deleteApkByUrl(String rawUrl) async {
    final url = rawUrl.trim();
    final provider = detectProvider(url);

    switch (provider) {
      case ApkStorageProvider.firebaseStorage:
        return _deleteFromFirebaseStorage(url);
      case ApkStorageProvider.supabaseStorage:
        return _deleteFromSupabaseStorage(url);
      case ApkStorageProvider.external:
      case ApkStorageProvider.none:
        return CloudApkDeleteResult(
          provider: provider,
          url: url,
          deleted: false,
          attempted: false,
        );
    }
  }

  static Future<CloudApkDeleteResult> _deleteFromFirebaseStorage(String url) async {
    if (Firebase.apps.isEmpty) {
      return CloudApkDeleteResult(
        provider: ApkStorageProvider.firebaseStorage,
        url: url,
        deleted: false,
        attempted: true,
        warning: 'Firebase സജ്ജമല്ലാത്തതിനാൽ Storage APK നീക്കം ചെയ്യാനായില്ല.',
      );
    }

    try {
      final ref = FirebaseStorage.instance.refFromURL(url);
      await ref.delete();
      return CloudApkDeleteResult(
        provider: ApkStorageProvider.firebaseStorage,
        url: url,
        deleted: true,
        attempted: true,
      );
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') {
        return CloudApkDeleteResult(
          provider: ApkStorageProvider.firebaseStorage,
          url: url,
          deleted: true,
          attempted: true,
        );
      }
      debugPrint('CloudStorageApkService Firebase delete notice: ${e.code} - ${e.message}');
      return CloudApkDeleteResult(
        provider: ApkStorageProvider.firebaseStorage,
        url: url,
        deleted: false,
        attempted: true,
        warning:
            'Firebase Storage APK (${e.code}) നീക്കം ചെയ്യാൻ അനുമതിയില്ല; ഫയർസ്റ്റോർ ലിങ്ക് മായ്ച്ചിട്ടുണ്ട്.',
      );
    } catch (e) {
      debugPrint('CloudStorageApkService Firebase parse/delete error: $e');
      return CloudApkDeleteResult(
        provider: ApkStorageProvider.firebaseStorage,
        url: url,
        deleted: false,
        attempted: true,
        warning: 'Firebase Storage APK നീക്കം ചെയ്യുന്നതിൽ പിശക്: $e',
      );
    }
  }

  static Future<CloudApkDeleteResult> _deleteFromSupabaseStorage(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return CloudApkDeleteResult(
        provider: ApkStorageProvider.supabaseStorage,
        url: url,
        deleted: false,
        attempted: false,
      );
    }

    final parsed = _extractSupabaseBucketAndPath(uri);
    if (parsed == null) {
      return CloudApkDeleteResult(
        provider: ApkStorageProvider.supabaseStorage,
        url: url,
        deleted: false,
        attempted: false,
        warning: 'Supabase Storage പാത്ത് വായിക്കാനായില്ല.',
      );
    }

    final origin = '${uri.scheme}://${uri.authority}';
    final apiKey = _resolveSupabaseKeyForOrigin(origin);
    if (apiKey == null) {
      return CloudApkDeleteResult(
        provider: ApkStorageProvider.supabaseStorage,
        url: url,
        deleted: false,
        attempted: false,
        warning:
            'Supabase Storage കീ (.env) ഈ URL-മായി പൊരുത്തപ്പെടാത്തതിനാൽ APK സ്റ്റോറേജിൽ നിന്ന് ഓട്ടോമാറ്റിക്കായി നീക്കം ചെയ്യാനായില്ല.',
      );
    }

    final headers = <String, String>{
      'apikey': apiKey,
      'Authorization': 'Bearer $apiKey',
      'Content-Type': 'application/json',
    };

    try {
      // 1. Official batch remove API: DELETE /storage/v1/object/<bucket> { prefixes: [objectPath] }
      final batchUri = Uri.parse(
        '$origin/storage/v1/object/${Uri.encodeComponent(parsed.bucket)}',
      );
      final batchResp = await http
          .delete(
            batchUri,
            headers: headers,
            body: jsonEncode({'prefixes': [parsed.objectPath]}),
          )
          .timeout(const Duration(seconds: 8));

      if (batchResp.statusCode >= 200 && batchResp.statusCode < 300) {
        try {
          final decoded = jsonDecode(batchResp.body);
          if (decoded is List && decoded.isNotEmpty) {
            return CloudApkDeleteResult(
              provider: ApkStorageProvider.supabaseStorage,
              url: url,
              deleted: true,
              attempted: true,
            );
          }
        } catch (_) {
          // Some gateways return non-JSON empty 200 on success; verify below.
        }
      }

      // 2. Single-object DELETE fallback
      final encodedObjectPath = parsed.objectPath
          .split('/')
          .where((s) => s.isNotEmpty)
          .map(Uri.encodeComponent)
          .join('/');
      final singleUri = Uri.parse(
        '$origin/storage/v1/object/${Uri.encodeComponent(parsed.bucket)}/$encodedObjectPath',
      );
      final singleResp = await http
          .delete(
            singleUri,
            headers: {'apikey': apiKey, 'Authorization': 'Bearer $apiKey'},
          )
          .timeout(const Duration(seconds: 8));

      if (singleResp.statusCode >= 200 && singleResp.statusCode < 300) {
        // Confirm object is no longer accessible if public URL
        final stillExists = await _doesPublicUrlExist(uri);
        if (!stillExists) {
          return CloudApkDeleteResult(
            provider: ApkStorageProvider.supabaseStorage,
            url: url,
            deleted: true,
            attempted: true,
          );
        }
      }

      if (singleResp.statusCode == 404 || !await _doesPublicUrlExist(uri)) {
        return CloudApkDeleteResult(
          provider: ApkStorageProvider.supabaseStorage,
          url: url,
          deleted: true,
          attempted: true,
        );
      }

      return CloudApkDeleteResult(
        provider: ApkStorageProvider.supabaseStorage,
        url: url,
        deleted: false,
        attempted: true,
        warning:
            'Supabase Storage APK നീക്കം ചെയ്യാൻ സ്റ്റോറേജ് DELETE പോളിസി/കീ അനുമതി ആവശ്യമാണ്; എങ്കിലും ആപ്പിൽ നിന്ന് അപ്‌ഡേറ്റ് നീക്കം ചെയ്തിട്ടുണ്ട്.',
      );
    } catch (e) {
      debugPrint('CloudStorageApkService Supabase delete error: $e');
      return CloudApkDeleteResult(
        provider: ApkStorageProvider.supabaseStorage,
        url: url,
        deleted: false,
        attempted: true,
        warning: 'Supabase Storage APK നീക്കം ചെയ്യുന്നതിൽ പിശക്: $e',
      );
    }
  }

  static Future<bool> _doesPublicUrlExist(Uri uri) async {
    try {
      final resp = await http.head(uri).timeout(const Duration(seconds: 4));
      return resp.statusCode >= 200 && resp.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  static ({String bucket, String objectPath})? _extractSupabaseBucketAndPath(Uri uri) {
    final segments = uri.pathSegments;
    final objectIdx = segments.indexOf('object');
    if (objectIdx == -1 || objectIdx + 2 >= segments.length) return null;

    final next = segments[objectIdx + 1].toLowerCase();
    final int bucketIdx;
    if (next == 'public' || next == 'authenticated' || next == 'sign') {
      bucketIdx = objectIdx + 2;
    } else {
      bucketIdx = objectIdx + 1;
    }

    if (bucketIdx + 1 >= segments.length) return null;
    final bucket = Uri.decodeComponent(segments[bucketIdx]);
    final objectPath = segments
        .sublist(bucketIdx + 1)
        .map(Uri.decodeComponent)
        .where((s) => s.isNotEmpty)
        .join('/');

    if (bucket.isEmpty || objectPath.isEmpty) return null;
    return (bucket: bucket, objectPath: objectPath);
  }

  static String? _resolveSupabaseKeyForOrigin(String urlOrigin) {
    if (!dotenv.isInitialized) return null;
    final envUrl = (dotenv.env['SUPABASE_URL'] ?? '').trim();
    final envUri = Uri.tryParse(envUrl);
    if (envUri == null ||
        '${envUri.scheme}://${envUri.authority}'.toLowerCase() !=
            urlOrigin.toLowerCase()) {
      return null;
    }

    final serviceKey = (dotenv.env['SUPABASE_SERVICE_ROLE_KEY'] ?? '').trim();
    if (serviceKey.isNotEmpty) return serviceKey;

    final anonKey = (dotenv.env['SUPABASE_ANON_KEY'] ?? '').trim();
    return anonKey.isNotEmpty ? anonKey : null;
  }
}
