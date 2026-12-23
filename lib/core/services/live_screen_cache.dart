import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Last confirmed live-screen state, scoped to the canonical email UID.
class LiveScreenCache {
  static const _prefix = 'live_screen_cache_';

  static Map<String, dynamic>? read(
    SharedPreferences? prefs,
    String canonicalEmailUid,
  ) {
    final owner = canonicalEmailUid.trim().toLowerCase();
    if (prefs == null || owner.isEmpty) return null;
    final raw = prefs.getString('$_prefix$owner');
    if (raw == null || raw.isEmpty) return null;
    try {
      final value = jsonDecode(raw);
      return value is Map<String, dynamic> ? value : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(
    String canonicalEmailUid, {
    required String liveScreen,
    required bool isApproved,
    required bool isBlocked,
  }) async {
    final owner = canonicalEmailUid.trim().toLowerCase();
    if (owner.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final next = jsonEncode({
      'live_screen': liveScreen,
      'is_approved': isApproved,
      'is_blocked': isBlocked,
    });
    if (prefs.getString('$_prefix$owner') != next) {
      await prefs.setString('$_prefix$owner', next);
    }
  }

  static Future<void> clear({String? canonicalEmailUid}) async {
    final prefs = await SharedPreferences.getInstance();
    final owner = canonicalEmailUid?.trim().toLowerCase();
    if (owner != null && owner.isNotEmpty) {
      await prefs.remove('$_prefix$owner');
      return;
    }
    for (final key in prefs.getKeys().where((key) => key.startsWith(_prefix))) {
      await prefs.remove(key);
    }
  }
}
