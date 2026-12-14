import 'dart:async';
import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

/// Preferred storage backend when uploading APK binaries or website ad media.
enum ApkUploadBackend {
  auto,
  firebaseStorage,
  supabaseStorage,
}

extension ApkUploadBackendX on ApkUploadBackend {
  String get label {
    switch (this) {
      case ApkUploadBackend.auto:
        return 'Auto (Firebase / Supabase)';
      case ApkUploadBackend.firebaseStorage:
        return 'Firebase Storage';
      case ApkUploadBackend.supabaseStorage:
        return 'Supabase Storage';
    }
  }
}

/// Outcome for uploading an APK or ad media artifact to cloud storage.
class CloudUploadResult {
  final ApkStorageProvider provider;
  final String downloadUrl;
  final String fileName;
  final String formattedSize;
  final int sizeBytes;
  final String? warning;

  const CloudUploadResult({
    required this.provider,
    required this.downloadUrl,
    required this.fileName,
    required this.formattedSize,
    required this.sizeBytes,
    this.warning,
  });

  bool get hasUrl => downloadUrl.trim().isNotEmpty;
}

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
  final List<String> deletedUrls;
  final List<String> failedUrls;
  final List<String> warnings;

  const CloudApkBatchDeleteSummary({
    required this.deletedCount,
    required this.attemptedCount,
    this.deletedUrls = const [],
    this.failedUrls = const [],
    required this.warnings,
  });
}

/// Represents a stored APK binary discovered in Firebase or Supabase Storage.
class StoredApkArtifact {
  final ApkStorageProvider provider;
  final String name;
  final String storageLocation;
  final String downloadUrl;
  final int sizeBytes;
  final String formattedSize;
  final String updatedAtIso;
  final bool isActiveLive;

  const StoredApkArtifact({
    required this.provider,
    required this.name,
    required this.storageLocation,
    required this.downloadUrl,
    this.sizeBytes = 0,
    this.formattedSize = '',
    this.updatedAtIso = '',
    this.isActiveLive = false,
  });

  StoredApkArtifact copyWith({bool? isActiveLive}) {
    return StoredApkArtifact(
      provider: provider,
      name: name,
      storageLocation: storageLocation,
      downloadUrl: downloadUrl,
      sizeBytes: sizeBytes,
      formattedSize: formattedSize,
      updatedAtIso: updatedAtIso,
      isActiveLive: isActiveLive ?? this.isActiveLive,
    );
  }
}

/// Deletes APK files hosted on Firebase Storage or Supabase Storage using their
/// download URLs so deleted or superseded updates leave no orphaned APKs behind.
class CloudStorageApkService {
  static const List<String> _apkBuckets = [
    'app_releases',
    'apks',
    'releases',
    'public',
  ];

  static String? canonicalStorageObjectKey(String rawUrl) {
    final clean = rawUrl.trim();
    if (clean.isEmpty) return null;
    final provider = detectProvider(clean);
    if (provider == ApkStorageProvider.firebaseStorage) {
      if (clean.toLowerCase().startsWith('gs://')) {
        return 'firebase:${clean.substring(5).toLowerCase()}';
      }
      final uri = Uri.tryParse(clean);
      if (uri != null) {
        final segments = uri.pathSegments;
        final oIdx = segments.indexOf('o');
        if (oIdx != -1 && oIdx + 1 < segments.length) {
          final encoded = segments.sublist(oIdx + 1).join('/');
          final decoded = Uri.decodeComponent(encoded).trim().toLowerCase();
          if (decoded.isNotEmpty) return 'firebase:$decoded';
        }
      }
    } else if (provider == ApkStorageProvider.supabaseStorage) {
      final uri = Uri.tryParse(clean);
      if (uri != null) {
        final parsed = _extractSupabaseBucketAndPath(uri);
        if (parsed != null) {
          return 'supabase:${parsed.bucket.toLowerCase()}/${parsed.objectPath.toLowerCase()}';
        }
      }
    }
    return 'url:${clean.toLowerCase()}';
  }

  static bool isSameStorageObject(String urlA, String urlB) {
    final a = urlA.trim();
    final b = urlB.trim();
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;
    final keyA = canonicalStorageObjectKey(a);
    final keyB = canonicalStorageObjectKey(b);
    return keyA != null && keyB != null && keyA == keyB;
  }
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

  static String formatByteSize(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  /// Uploads an `.apk` binary from memory (works identically on Web & mobile)
  /// cleanly into cloud storage, returning its public download URL and size.
  static Future<CloudUploadResult> uploadApkBytes({
    required Uint8List bytes,
    required String fileName,
    ApkUploadBackend backend = ApkUploadBackend.auto,
    void Function(double progress)? onProgress,
  }) async {
    final cleanName = _sanitizeStorageFileName(
      fileName,
      fallbackName: 'kurichiyar_matrimony.apk',
    );
    final objectPath = '${DateTime.now().millisecondsSinceEpoch}_$cleanName';
    const contentType = 'application/vnd.android.package-archive';

    return _uploadWithBackendFallback(
      bytes: bytes,
      displayName: cleanName,
      firebasePaths: ['app_releases/$objectPath'],
      supabaseBuckets: const ['app_releases', 'apks', 'releases', 'public'],
      supabaseObjectPath: objectPath,
      contentType: contentType,
      backend: backend,
      onProgress: onProgress,
    );
  }

  /// Uploads a Photo (`image/*`) or Video (`video/*`) ad asset for the public
  /// website & app notice banner cleanly into cloud storage.
  static Future<CloudUploadResult> uploadAdMediaBytes({
    required Uint8List bytes,
    required String fileName,
    required String mediaType,
    ApkUploadBackend backend = ApkUploadBackend.auto,
    void Function(double progress)? onProgress,
  }) async {
    final isVideo = mediaType.trim().toLowerCase() == 'video';
    final cleanName = _sanitizeStorageFileName(
      fileName,
      fallbackName: isVideo ? 'website_ad.mp4' : 'website_ad.jpg',
    );
    final ext = cleanName.contains('.')
        ? cleanName.split('.').last.toLowerCase()
        : '';
    final contentType = isVideo
        ? (ext == 'webm' ? 'video/webm' : 'video/mp4')
        : (ext == 'png'
            ? 'image/png'
            : ext == 'webp'
                ? 'image/webp'
                : 'image/jpeg');
    final objectPath = '${DateTime.now().millisecondsSinceEpoch}_$cleanName';

    return _uploadWithBackendFallback(
      bytes: bytes,
      displayName: cleanName,
      firebasePaths: [
        'admin_ads/$objectPath',
        'feed_media/admin_ads/$objectPath',
      ],
      supabaseBuckets: const ['admin_ads', 'stories', 'public'],
      supabaseObjectPath: 'admin_ads/$objectPath',
      contentType: contentType,
      backend: backend,
      onProgress: onProgress,
    );
  }

  static Future<CloudUploadResult> _uploadWithBackendFallback({
    required Uint8List bytes,
    required String displayName,
    required List<String> firebasePaths,
    required List<String> supabaseBuckets,
    required String supabaseObjectPath,
    required String contentType,
    required ApkUploadBackend backend,
    void Function(double progress)? onProgress,
  }) async {
    final sizeLabel = formatByteSize(bytes.length);
    if (bytes.isEmpty) {
      return CloudUploadResult(
        provider: ApkStorageProvider.none,
        downloadUrl: '',
        fileName: displayName,
        formattedSize: sizeLabel,
        sizeBytes: 0,
        warning: 'തിരഞ്ഞെടുത്ത ഫയൽ ശൂന്യമാണ്.',
      );
    }

    final warnings = <String>[];

    if (backend == ApkUploadBackend.firebaseStorage ||
        backend == ApkUploadBackend.auto) {
      for (final path in firebasePaths) {
        final fbResult = await _uploadBytesToFirebase(
          bytes: bytes,
          storagePath: path,
          displayName: displayName,
          contentType: contentType,
          onProgress: onProgress,
        );
        if (fbResult.hasUrl) return fbResult;
        if (fbResult.warning != null && fbResult.warning!.isNotEmpty) {
          warnings.add(fbResult.warning!);
        }
      }
      if (backend == ApkUploadBackend.firebaseStorage) {
        return CloudUploadResult(
          provider: ApkStorageProvider.firebaseStorage,
          downloadUrl: '',
          fileName: displayName,
          formattedSize: sizeLabel,
          sizeBytes: bytes.length,
          warning: warnings.isNotEmpty
              ? warnings.join('\n')
              : 'Firebase Storage അപ്‌ലോഡ് പരാജയപ്പെട്ടു.',
        );
      }
    }

    if (backend == ApkUploadBackend.supabaseStorage ||
        backend == ApkUploadBackend.auto) {
      final sbResult = await _uploadBytesToSupabase(
        bytes: bytes,
        candidateBuckets: supabaseBuckets,
        objectPath: supabaseObjectPath,
        displayName: displayName,
        contentType: contentType,
        onProgress: onProgress,
      );
      if (sbResult.hasUrl) return sbResult;
      if (sbResult.warning != null && sbResult.warning!.isNotEmpty) {
        warnings.add(sbResult.warning!);
      }
    }

    return CloudUploadResult(
      provider: ApkStorageProvider.none,
      downloadUrl: '',
      fileName: displayName,
      formattedSize: sizeLabel,
      sizeBytes: bytes.length,
      warning: warnings.isNotEmpty
          ? warnings.join('\n')
          : 'ക്ലൗഡ് സ്റ്റോറേജ് അപ്‌ലോഡ് പൂർത്തിയാക്കാനായില്ല. നേരിട്ടുള്ള APK/Media ലിങ്ക് നൽകുക.',
    );
  }

  static Future<CloudUploadResult> _uploadBytesToFirebase({
    required Uint8List bytes,
    required String storagePath,
    required String displayName,
    required String contentType,
    void Function(double progress)? onProgress,
  }) async {
    final sizeLabel = formatByteSize(bytes.length);
    if (Firebase.apps.isEmpty) {
      return CloudUploadResult(
        provider: ApkStorageProvider.firebaseStorage,
        downloadUrl: '',
        fileName: displayName,
        formattedSize: sizeLabel,
        sizeBytes: bytes.length,
        warning: 'Firebase സജ്ജമല്ലാത്തതിനാൽ Firebase Storage അപ്‌ലോഡ് സാധ്യമല്ല.',
      );
    }

    StreamSubscription<TaskSnapshot>? sub;
    try {
      final ref = FirebaseStorage.instance.ref(storagePath);
      final task = ref.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      sub = task.snapshotEvents.listen((snap) {
        if (snap.totalBytes > 0) {
          onProgress?.call((snap.bytesTransferred / snap.totalBytes).clamp(0.0, 1.0));
        }
      });
      await task.timeout(const Duration(minutes: 6));
      final url = await ref.getDownloadURL();
      onProgress?.call(1.0);
      return CloudUploadResult(
        provider: ApkStorageProvider.firebaseStorage,
        downloadUrl: url,
        fileName: displayName,
        formattedSize: sizeLabel,
        sizeBytes: bytes.length,
      );
    } on FirebaseException catch (e) {
      debugPrint('CloudStorageApkService Firebase upload error: ${e.code} - ${e.message}');
      return CloudUploadResult(
        provider: ApkStorageProvider.firebaseStorage,
        downloadUrl: '',
        fileName: displayName,
        formattedSize: sizeLabel,
        sizeBytes: bytes.length,
        warning: 'Firebase Storage ($storagePath): ${e.code}',
      );
    } catch (e) {
      debugPrint('CloudStorageApkService Firebase upload notice: $e');
      return CloudUploadResult(
        provider: ApkStorageProvider.firebaseStorage,
        downloadUrl: '',
        fileName: displayName,
        formattedSize: sizeLabel,
        sizeBytes: bytes.length,
        warning: 'Firebase Storage അപ്‌ലോഡ് പിശക്: $e',
      );
    } finally {
      await sub?.cancel();
    }
  }

  static Future<CloudUploadResult> _uploadBytesToSupabase({
    required Uint8List bytes,
    required List<String> candidateBuckets,
    required String objectPath,
    required String displayName,
    required String contentType,
    void Function(double progress)? onProgress,
  }) async {
    final sizeLabel = formatByteSize(bytes.length);
    final origin = _resolveSupabaseUrl();
    if (origin == null) {
      return CloudUploadResult(
        provider: ApkStorageProvider.supabaseStorage,
        downloadUrl: '',
        fileName: displayName,
        formattedSize: sizeLabel,
        sizeBytes: bytes.length,
        warning: 'Supabase URL ലഭ്യമല്ല (.env പരിശോധിക്കുക).',
      );
    }

    final authToken = await _resolveSupabaseUploadToken(origin);
    if (authToken == null) {
      return CloudUploadResult(
        provider: ApkStorageProvider.supabaseStorage,
        downloadUrl: '',
        fileName: displayName,
        formattedSize: sizeLabel,
        sizeBytes: bytes.length,
        warning: 'Supabase Storage കീ ലഭ്യമല്ലാത്തതിനാൽ അപ്‌ലോഡ് ചെയ്യാനായില്ല.',
      );
    }

    final anonKey = (dotenv.isInitialized ? dotenv.env['SUPABASE_ANON_KEY'] : null)
            ?.trim() ??
        '';
    final apikeyHeader = anonKey.isNotEmpty ? anonKey : authToken;
    String? lastError;

    for (final bucket in candidateBuckets) {
      try {
        final encodedPath = objectPath
            .split('/')
            .where((s) => s.isNotEmpty)
            .map(Uri.encodeComponent)
            .join('/');
        final uploadUri = Uri.parse(
          '$origin/storage/v1/object/${Uri.encodeComponent(bucket)}/$encodedPath',
        );
        onProgress?.call(0.15);
        final resp = await http
            .post(
              uploadUri,
              headers: {
                'apikey': apikeyHeader,
                'Authorization': 'Bearer $authToken',
                'Content-Type': contentType,
                'x-upsert': 'true',
              },
              body: bytes,
            )
            .timeout(const Duration(minutes: 6));

        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          onProgress?.call(1.0);
          final publicUrl =
              '$origin/storage/v1/object/public/${Uri.encodeComponent(bucket)}/$encodedPath';
          return CloudUploadResult(
            provider: ApkStorageProvider.supabaseStorage,
            downloadUrl: publicUrl,
            fileName: displayName,
            formattedSize: sizeLabel,
            sizeBytes: bytes.length,
          );
        }
        lastError = 'Supabase bucket "$bucket" (${resp.statusCode}): ${resp.body}';
      } catch (e) {
        lastError = 'Supabase bucket "$bucket" error: $e';
      }
    }

    return CloudUploadResult(
      provider: ApkStorageProvider.supabaseStorage,
      downloadUrl: '',
      fileName: displayName,
      formattedSize: sizeLabel,
      sizeBytes: bytes.length,
      warning: lastError ?? 'Supabase Storage ബക്കറ്റ് അപ്‌ലോഡ് അനുമതി ലഭിച്ചില്ല.',
    );
  }

  static String? _resolveSupabaseUrl() {
    if (!dotenv.isInitialized) return null;
    final raw = (dotenv.env['SUPABASE_URL'] ?? '').trim();
    if (raw.isEmpty) return null;
    return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  }

  static Future<String?> _resolveSupabaseUploadToken(String origin) async {
    if (!dotenv.isInitialized) return null;
    final serviceKey = (dotenv.env['SUPABASE_SERVICE_ROLE_KEY'] ?? '').trim();
    if (serviceKey.isNotEmpty) return serviceKey;

    final anonKey = (dotenv.env['SUPABASE_ANON_KEY'] ?? '').trim();
    if (anonKey.isEmpty) return null;

    // Sign in with existing authenticated uploader account pattern if password auth is enabled.
    try {
      final resp = await http
          .post(
            Uri.parse('$origin/auth/v1/token?grant_type=password'),
            headers: {
              'apikey': anonKey,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'email': 'story_user@kurichiyarmatrimony.in',
              'password': 'Kurichiyar@2026',
            }),
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map && decoded['access_token'] != null) {
          final token = decoded['access_token'].toString().trim();
          if (token.isNotEmpty) return token;
        }
      }
    } catch (_) {}

    return anonKey;
  }

  static String _sanitizeStorageFileName(
    String rawName, {
    required String fallbackName,
  }) {
    final base = rawName.trim().split('/').last.split('\\').last;
    final sanitized = base.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    return sanitized.isEmpty ? fallbackName : sanitized;
  }

  static Future<CloudApkDeleteResult> deleteFileByUrl(String rawUrl) =>
      deleteApkByUrl(rawUrl);

  static Future<CloudApkBatchDeleteSummary> deleteMultipleApks(
    Iterable<String> rawUrls, {
    Set<String> excludeUrls = const {},
  }) async {
    final normalizedExcludes = excludeUrls
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();

    bool isExcluded(String candidate) {
      if (normalizedExcludes.contains(candidate)) return true;
      for (final ex in normalizedExcludes) {
        if (isSameStorageObject(candidate, ex)) return true;
      }
      return false;
    }

    final seenKeys = <String>{};
    final uniqueTargets = <String>[];
    for (final raw in rawUrls) {
      final candidate = raw.trim();
      if (candidate.isEmpty || isExcluded(candidate)) continue;
      final key = canonicalStorageObjectKey(candidate) ?? candidate;
      if (seenKeys.add(key)) {
        uniqueTargets.add(candidate);
      }
    }

    int deletedCount = 0;
    int attemptedCount = 0;
    final deletedUrls = <String>[];
    final failedUrls = <String>[];
    final warnings = <String>[];

    for (final url in uniqueTargets) {
      final res = await deleteApkByUrl(url);
      if (res.attempted) attemptedCount++;
      if (res.deleted) {
        deletedCount++;
        deletedUrls.add(url);
      } else if (res.attempted) {
        failedUrls.add(url);
      }
      if (res.warning != null && res.warning!.isNotEmpty) {
        warnings.add(res.warning!);
      }
    }

    return CloudApkBatchDeleteSummary(
      deletedCount: deletedCount,
      attemptedCount: attemptedCount,
      deletedUrls: deletedUrls,
      failedUrls: failedUrls,
      warnings: warnings,
    );
  }

  /// Lists APK files stored in Firebase (`app_releases/`) and Supabase storage
  /// buckets so admins can inspect or manually clean up orphaned APK files.
  static Future<({List<StoredApkArtifact> items, List<String> warnings})>
      listStoredApkArtifacts() async {
    final items = <StoredApkArtifact>[];
    final warnings = <String>[];

    if (Firebase.apps.isNotEmpty) {
      try {
        final listResult =
            await FirebaseStorage.instance.ref('app_releases').listAll();
        for (final ref in listResult.items) {
          if (!ref.name.toLowerCase().endsWith('.apk')) continue;
          try {
            final url = await ref.getDownloadURL();
            int sizeBytes = 0;
            String updatedIso = '';
            try {
              final meta = await ref.getMetadata();
              sizeBytes = meta.size ?? 0;
              updatedIso =
                  (meta.updated ?? meta.timeCreated)?.toIso8601String() ?? '';
            } catch (_) {}
            items.add(
              StoredApkArtifact(
                provider: ApkStorageProvider.firebaseStorage,
                name: ref.name,
                storageLocation: ref.fullPath,
                downloadUrl: url,
                sizeBytes: sizeBytes,
                formattedSize: formatByteSize(sizeBytes),
                updatedAtIso: updatedIso,
              ),
            );
          } catch (_) {}
        }
      } on FirebaseException catch (e) {
        if (e.code != 'object-not-found') {
          warnings.add('Firebase Storage APK ലിസ്റ്റ് ചെയ്യുന്നതിൽ പരിമിതി: ${e.code}');
        }
      } catch (e) {
        warnings.add('Firebase Storage ലിസ്റ്റ് പിശക്: $e');
      }
    }

    final sbItems = await _listSupabaseApkArtifacts();
    items.addAll(sbItems);

    items.sort((a, b) => b.updatedAtIso.compareTo(a.updatedAtIso));
    return (items: items, warnings: warnings);
  }

  static Future<List<StoredApkArtifact>> _listSupabaseApkArtifacts() async {
    final origin = _resolveSupabaseUrl();
    if (origin == null) return const [];
    final token = await _resolveSupabaseUploadToken(origin);
    if (token == null) return const [];
    final anonKey =
        (dotenv.isInitialized ? dotenv.env['SUPABASE_ANON_KEY'] : null)
                ?.trim() ??
            '';
    final apikeyHeader = anonKey.isNotEmpty ? anonKey : token;

    final results = <StoredApkArtifact>[];
    for (final bucket in _apkBuckets) {
      try {
        final uri = Uri.parse(
          '$origin/storage/v1/object/list/${Uri.encodeComponent(bucket)}',
        );
        final resp = await http
            .post(
              uri,
              headers: {
                'apikey': apikeyHeader,
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'prefix': '',
                'limit': 100,
                'offset': 0,
                'sortBy': {'column': 'created_at', 'order': 'desc'},
              }),
            )
            .timeout(const Duration(seconds: 6));
        if (resp.statusCode < 200 || resp.statusCode >= 300) continue;
        final decoded = jsonDecode(resp.body);
        if (decoded is! List) continue;
        for (final raw in decoded) {
          if (raw is! Map) continue;
          final name = (raw['name'] ?? '').toString().trim();
          if (!name.toLowerCase().endsWith('.apk')) continue;
          final meta = raw['metadata'];
          int sizeBytes = 0;
          if (meta is Map && meta['size'] is num) {
            sizeBytes = (meta['size'] as num).toInt();
          }
          final updatedAt =
              (raw['updated_at'] ?? raw['created_at'] ?? '').toString().trim();
          final encodedName = name
              .split('/')
              .where((s) => s.isNotEmpty)
              .map(Uri.encodeComponent)
              .join('/');
          final publicUrl =
              '$origin/storage/v1/object/public/${Uri.encodeComponent(bucket)}/$encodedName';
          results.add(
            StoredApkArtifact(
              provider: ApkStorageProvider.supabaseStorage,
              name: name,
              storageLocation: '$bucket/$name',
              downloadUrl: publicUrl,
              sizeBytes: sizeBytes,
              formattedSize: formatByteSize(sizeBytes),
              updatedAtIso: updatedAt,
            ),
          );
        }
      } catch (_) {}
    }
    return results;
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

    final resolvedAuthToken =
        (await _resolveSupabaseUploadToken(origin)) ?? apiKey;
    final anonOrKey =
        (dotenv.isInitialized ? dotenv.env['SUPABASE_ANON_KEY'] : null)
                ?.trim() ??
            '';
    final apikeyHeader = anonOrKey.isNotEmpty ? anonOrKey : apiKey;

    final headers = <String, String>{
      'apikey': apikeyHeader,
      'Authorization': 'Bearer $resolvedAuthToken',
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
            headers: {
              'apikey': apikeyHeader,
              'Authorization': 'Bearer $resolvedAuthToken',
            },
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
