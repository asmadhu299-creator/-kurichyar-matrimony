import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'admin_app_update_models.dart';

/// Best-effort Supabase `app_updates` sync helper used alongside Firestore
/// (`app_config/*`) so the public website & app share consistent release rows.
class AdminSupabaseUpdateHelper {
  static (String url, String key)? _readConfig() {
    if (!dotenv.isInitialized) return null;
    final url = dotenv.env['SUPABASE_URL']?.trim() ?? '';
    final key = dotenv.env['SUPABASE_ANON_KEY']?.trim() ?? '';
    if (url.isEmpty || key.isEmpty) return null;
    return (url.endsWith('/') ? url.substring(0, url.length - 1) : url, key);
  }

  static Future<List<AdminReleaseRecord>> fetchReleases() async {
    final cfg = _readConfig();
    if (cfg == null) return const [];
    try {
      final uri = Uri.parse(
        '${cfg.$1}/rest/v1/app_updates?select=*&order=created_at.desc&limit=10',
      );
      final resp = await http.get(
        uri,
        headers: {'apikey': cfg.$2, 'Authorization': 'Bearer ${cfg.$2}'},
      ).timeout(const Duration(seconds: 4));

      if (resp.statusCode != 200) return const [];
      final decoded = jsonDecode(resp.body);
      if (decoded is! List) return const [];
      return decoded.whereType<Map>().map((raw) {
        final map = Map<String, dynamic>.from(raw);
        return AdminReleaseRecord.fromMap(
          map,
          id: 'sb_${map['id'] ?? map['apk_url'] ?? ''}',
          source: 'Supabase (app_updates)',
          supabaseId: map['id']?.toString(),
        );
      }).toList();
    } catch (e) {
      debugPrint('AdminSupabaseUpdateHelper list notice: $e');
      return const [];
    }
  }

  static Future<String?> insertRelease({
    required String versionName,
    required int versionCode,
    required String apkUrl,
    required String releaseNotes,
    required bool forceUpdate,
  }) async {
    final cfg = _readConfig();
    if (cfg == null) return null;
    try {
      final uri = Uri.parse('${cfg.$1}/rest/v1/app_updates');
      final resp = await http
          .post(
            uri,
            headers: {
              'apikey': cfg.$2,
              'Authorization': 'Bearer ${cfg.$2}',
              'Content-Type': 'application/json',
              'Prefer': 'return=minimal',
            },
            body: jsonEncode({
              'version_name': versionName,
              'version_code': versionCode,
              'apk_url': apkUrl,
              'release_notes': releaseNotes,
              'force_update': forceUpdate,
            }),
          )
          .timeout(const Duration(seconds: 4));
      if (resp.statusCode >= 400) {
        return 'വെബ്സൈറ്റ് (Supabase app_updates) അപ്‌ഡേറ്റ് ചെയ്യാൻ RLS അനുമതിയില്ല (Firestore അപ്‌ഡേറ്റ് സേവ് ആയി).';
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> deleteRowsExcept({
    required int versionCode,
    required String apkUrl,
  }) async {
    final cfg = _readConfig();
    if (cfg == null) return null;
    try {
      final rows = await fetchReleases();
      bool hadFailure = false;
      for (final row in rows) {
        if (row.versionCode == versionCode && row.apkUrl == apkUrl) continue;
        final warn = await deleteRelease(row);
        if (warn != null) hadFailure = true;
      }
      if (hadFailure) {
        return 'Supabase app_updates-ലെ പഴയ വരികൾ RLS കാരണം നീക്കം ചെയ്യാനായില്ല.';
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> deleteRelease(AdminReleaseRecord record) async {
    final cfg = _readConfig();
    if (cfg == null) return null;
    try {
      String query;
      if (record.supabaseId != null && record.supabaseId!.isNotEmpty) {
        query = 'id=eq.${Uri.encodeQueryComponent(record.supabaseId!)}';
      } else if (record.versionCode > 0) {
        query = 'version_code=eq.${record.versionCode}';
      } else if (record.versionName.trim().isNotEmpty) {
        query =
            'version_name=eq.${Uri.encodeQueryComponent(record.versionName.trim())}';
      } else if (record.apkUrl.isNotEmpty) {
        query = 'apk_url=eq.${Uri.encodeQueryComponent(record.apkUrl)}';
      } else {
        return null;
      }
      final uri = Uri.parse('${cfg.$1}/rest/v1/app_updates?$query');
      final resp = await http
          .delete(
            uri,
            headers: {'apikey': cfg.$2, 'Authorization': 'Bearer ${cfg.$2}'},
          )
          .timeout(const Duration(seconds: 4));
      if (resp.statusCode >= 400) {
        return 'Supabase app_updates-ലെ പഴയ വരി RLS കാരണം ഓട്ടോമാറ്റിക്കായി നീക്കം ചെയ്യാനായില്ല.';
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
