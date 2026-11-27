import 'package:cloud_firestore/cloud_firestore.dart';

/// Centralized Data Sanitizer to prevent "InvalidType" & "Unsupported operation" errors.
/// Guards Firestore writes, Hive cache, SharedPreferences, and jsonEncode against non-serializable objects.
class SerializationSanitizer {
  /// Sanitizes any value for JSON encoding or Hive local cache storage.
  static dynamic sanitizeForCache(dynamic val) {
    if (val == null) return null;

    if (val is Timestamp) {
      return val.toDate().toIso8601String();
    } else if (val is DateTime) {
      return val.toIso8601String();
    } else if (val is FieldValue) {
      return DateTime.now().toIso8601String();
    } else if (val is num) {
      if (val.isNaN || val.isInfinite) return 0;
      return val;
    } else if (val is String || val is bool) {
      return val;
    } else if (val is Map) {
      final sanitizedMap = <String, dynamic>{};
      val.forEach((key, value) {
        if (key != null) {
          sanitizedMap[key.toString()] = sanitizeForCache(value);
        }
      });
      return sanitizedMap;
    } else if (val is List) {
      return val.map(sanitizeForCache).toList();
    } else if (val is Set) {
      return val.map(sanitizeForCache).toList();
    }

    try {
      return val.toString();
    } catch (_) {
      return null;
    }
  }

  /// Guards Firestore payload maps by ensuring FieldValue objects are not inside nested arrays.
  static Map<String, dynamic> sanitizeForFirestore(Map<String, dynamic> data) {
    final sanitized = <String, dynamic>{};
    data.forEach((key, val) {
      sanitized[key] = _sanitizeFirestoreValue(val, false);
    });
    return sanitized;
  }

  static dynamic _sanitizeFirestoreValue(dynamic val, bool insideArray) {
    if (val == null) return null;

    if (val is FieldValue) {
      return insideArray ? Timestamp.now() : val;
    } else if (val is Timestamp || val is DateTime) {
      return val;
    } else if (val is num) {
      if (val.isNaN || val.isInfinite) return 0;
      return val;
    } else if (val is Map) {
      final res = <String, dynamic>{};
      val.forEach((k, v) {
        res[k.toString()] = _sanitizeFirestoreValue(v, insideArray);
      });
      return res;
    } else if (val is List) {
      return val.map((item) => _sanitizeFirestoreValue(item, true)).toList();
    }

    return val;
  }
}
