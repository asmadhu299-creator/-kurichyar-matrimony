import 'package:cloud_firestore/cloud_firestore.dart';
import '../enums.dart';
import '../../services/profile_email_lookup_helper.dart';
import '../../utils/email_helper.dart';
import 'user_account_status_parser.dart' as status_parser;

/// Shared fault-tolerant field parsers for Firestore -> UserProfile deserialization.
class UserProfileParseHelpers {
  static bool? parseNullableBool(dynamic v) {
    if (v == null) return null;
    if (v is bool) return v;
    if (v is num) return v != 0;
    final s = v.toString().trim().toLowerCase();
    if (s == 'true' || s == '1' || s == 'yes') return true;
    if (s == 'false' || s == '0' || s == 'no') return false;
    return null;
  }

  static bool parseBool(dynamic v, {bool fallback = false}) => parseNullableBool(v) ?? fallback;

  static Map<String, dynamic>? parseMapStringDynamic(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : null;

  static DateTime? parseDateFlexible(dynamic v) {
    if (v == null) return null;
    if (v is DateTime) return v;
    if (v is Timestamp) return v.toDate();
    if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
    final str = v.toString().trim();
    if (str.isEmpty || str == 'null') return null;
    final dateOnly = str.contains('T') ? str.split('T')[0] : (str.contains(' ') ? str.split(' ')[0] : str);
    final parsed = DateTime.tryParse(dateOnly);
    if (parsed != null) return parsed;
    final parts = dateOnly.contains('/') ? dateOnly.split('/') : (dateOnly.contains('-') ? dateOnly.split('-') : null);
    if (parts != null && parts.length == 3) {
      if (parts[0].length == 4) {
        final y = int.tryParse(parts[0]), m = int.tryParse(parts[1]), d = int.tryParse(parts[2]);
        if (y != null && m != null && d != null) return DateTime(y, m, d);
      } else if (parts[2].length == 4) {
        final d = int.tryParse(parts[0]), m = int.tryParse(parts[1]), y = int.tryParse(parts[2]);
        if (y != null && m != null && d != null) return DateTime(y, m, d);
      }
    }
    return DateTime.tryParse(str);
  }

  static String extractNormalizedEmail(Map<String, dynamic> row) {
    final candidates = [
      row['email'],
      row['real_email'],
      row['user_email'],
      row['contact_email'],
      if ((row['id'] ?? '').toString().contains('@')) row['id'],
    ];
    for (final raw in candidates) {
      final normalized = ProfileEmailLookupHelper.normalizeEmail(getSafeEmail(raw));
      if (normalized.isNotEmpty) return normalized;
    }
    return '';
  }

  static String extractBestName(Map<String, dynamic> row) {
    final raw = row['full_name'] ??
        row['fullName'] ??
        row['display_name'] ??
        row['displayName'] ??
        row['name'] ??
        row['candidate_name'] ??
        row['candidateName'] ??
        row['user_name'] ??
        row['userName'] ??
        row['member_name'] ??
        row['memberName'] ??
        row['first_name'] ??
        row['firstName'];
    final s = (raw ?? '').toString().trim();
    return (s.isNotEmpty && s.toLowerCase() != 'unknown' && s.toLowerCase() != 'null') ? s : 'അംഗം';
  }

  static AccountStatus parseAccountStatusSafe(Map<String, dynamic> row) =>
      status_parser.parseAccountStatusSafe(row);
}
