import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tracks and enforces the strict 5-minute (300s) daily call limit per user,
/// resetting automatically at midnight by local calendar date.
class DailyCallLimitService {
  DailyCallLimitService._();
  static final DailyCallLimitService instance = DailyCallLimitService._();

  static const int maxDailySeconds = 300;
  static const String limitReachedMessageMl =
      'ഇന്നത്തെ 5 മിനിറ്റ് (300 സെക്കൻഡ്) കോൾ പരിധി പൂർത്തിയായി. നാളെ വീണ്ടും വിളിക്കാം.';

  static String dateKeyFor([DateTime? now]) {
    final dt = now ?? DateTime.now();
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  static String prefsKeyFor(String userId, {DateTime? now}) =>
      'call_daily_used_s_${userId.trim()}_${dateKeyFor(now)}';

  static String formatSeconds(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final mins = (safe ~/ 60).toString().padLeft(2, '0');
    final secs = (safe % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  /// Returns seconds already used on the current calendar date for [userId].
  Future<int> getUsedSecondsToday(String userId, {DateTime? now, bool checkRemote = true}) async {
    final uid = userId.trim();
    if (uid.isEmpty) return 0;
    var localUsed = 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      localUsed = (prefs.getInt(prefsKeyFor(uid, now: now)) ?? 0).clamp(0, maxDailySeconds);
    } catch (_) {}

    if (!checkRemote || Firebase.apps.isEmpty) return localUsed;
    var remoteUsed = 0;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('call_daily_usage')
          .doc('${uid}_${dateKeyFor(now)}')
          .get()
          .timeout(const Duration(seconds: 2));
      final raw = doc.data()?['used_seconds'];
      if (raw is num) remoteUsed = raw.toInt().clamp(0, maxDailySeconds);
    } catch (e) {
      debugPrint('[DailyCallLimitService] Remote check fallback to local: $e');
    }
    final merged = localUsed > remoteUsed ? localUsed : remoteUsed;
    if (merged > localUsed) await _saveLocal(uid, merged, now: now);
    return merged;
  }

  /// Returns remaining call seconds today (`0..300`) for [userId].
  Future<int> getRemainingSecondsToday(String userId, {DateTime? now, bool checkRemote = true}) async {
    final used = await getUsedSecondsToday(userId, now: now, checkRemote: checkRemote);
    return (maxDailySeconds - used).clamp(0, maxDailySeconds);
  }

  /// Records [deltaSeconds] elapsed during an active connected call and returns remaining seconds.
  Future<int> recordElapsedSeconds(String userId, int deltaSeconds, {DateTime? now}) async {
    final uid = userId.trim();
    if (uid.isEmpty || deltaSeconds <= 0) {
      return getRemainingSecondsToday(uid, now: now, checkRemote: false);
    }
    final current = await getUsedSecondsToday(uid, now: now, checkRemote: false);
    final updated = (current + deltaSeconds).clamp(0, maxDailySeconds);
    await _saveLocal(uid, updated, now: now);
    _syncRemote(uid, updated, now: now);
    return (maxDailySeconds - updated).clamp(0, maxDailySeconds);
  }

  Future<void> _saveLocal(String uid, int usedSeconds, {DateTime? now}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(prefsKeyFor(uid, now: now), usedSeconds.clamp(0, maxDailySeconds));
    } catch (_) {}
  }

  void _syncRemote(String uid, int usedSeconds, {DateTime? now}) {
    if (Firebase.apps.isEmpty) return;
    try {
      final dk = dateKeyFor(now);
      FirebaseFirestore.instance.collection('call_daily_usage').doc('${uid}_$dk').set({
        'user_id': uid,
        'date_key': dk,
        'used_seconds': usedSeconds.clamp(0, maxDailySeconds),
        'limit_seconds': maxDailySeconds,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).catchError((_) {});
    } catch (_) {}
  }
}
