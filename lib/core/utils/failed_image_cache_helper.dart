import 'package:flutter/foundation.dart';

/// In-memory cache helper tracking photo URLs that returned 404, 403, or failed to load.
/// Prevents repetitive network error logging and CORS retry loops across rebuilds.
class FailedImageCacheHelper {
  FailedImageCacheHelper._();

  static final Set<String> _failedUrls = {};

  /// Normalizes a URL string for cache key matching.
  static String _normalize(String? url) {
    if (url == null) return '';
    return url.trim().replaceAll('"', '').replaceAll("'", '');
  }

  /// Marks a URL as failed so subsequent render calls bypass network fetching.
  static void markUrlFailed(String? url) {
    final clean = _normalize(url);
    if (clean.isNotEmpty) {
      _failedUrls.add(clean);
      if (kDebugMode) {
        debugPrint('[FailedImageCacheHelper] Marked URL failed: ${clean.length > 60 ? "${clean.substring(0, 60)}..." : clean}');
      }
    }
  }

  /// Returns true if the given URL has previously failed to load.
  static bool isUrlFailed(String? url) {
    final clean = _normalize(url);
    if (clean.isEmpty) return true;
    return _failedUrls.contains(clean);
  }

  /// Clears all recorded failed URLs.
  static void clear() {
    _failedUrls.clear();
  }
}
