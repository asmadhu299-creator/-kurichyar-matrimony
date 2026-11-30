import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Enforces 45s timestamp freshness and persistent deduplication for incoming calls.
class CallSignalGuard {
  CallSignalGuard._();
  static final CallSignalGuard instance = CallSignalGuard._();

  static const int maxActiveCallAgeSeconds = 45;
  static const String _prefsKey = 'handled_call_ids_v1';
  static const Set<String> activeRingingStatuses = {'calling', 'ringing', 'waiting'};
  static const Set<String> terminalStatuses = {
    'ended', 'rejected', 'timeout', 'cancelled', 'missed', 'declined',
    'accepted', 'answered', 'no-answer', 'no_answer', 'busy', 'failed',
    'connected', 'in-progress', 'expired',
  };

  final Set<String> _handledIds = <String>{};
  final List<String> _handledOrder = <String>[];
  bool _loadedPrefs = false;

  Future<void> loadPersistedHandledIds() async {
    if (_loadedPrefs) return;
    _loadedPrefs = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final id in prefs.getStringList(_prefsKey) ?? const <String>[]) {
        final clean = id.trim();
        if (clean.isNotEmpty && _handledIds.add(clean)) _handledOrder.add(clean);
      }
    } catch (_) {}
  }

  bool isHandled(String callId) => _handledIds.contains(callId.trim());

  Future<void> markHandled(String callId) async {
    final clean = callId.trim();
    if (clean.isEmpty) return;
    if (_handledIds.add(clean)) {
      _handledOrder.add(clean);
      if (_handledOrder.length > 250) _handledIds.remove(_handledOrder.removeAt(0));
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList(_prefsKey, _handledOrder);
      } catch (_) {}
    }
  }

  void resetForTest() {
    _handledIds.clear();
    _handledOrder.clear();
    _loadedPrefs = false;
  }

  static bool isTerminalStatus(String status) => terminalStatuses.contains(status.trim().toLowerCase());
  static bool isRingingStatus(String status) => activeRingingStatuses.contains(status.trim().toLowerCase());

  static DateTime? extractSignalTimestamp(Map<String, dynamic> data) {
    final raw = data['ringing_started_at'] ?? data['created_at'] ?? data['createdAt'] ??
        data['timestamp'] ?? data['created_at_ms'] ?? data['updated_at'] ?? data['updatedAt'];
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is num) {
      final v = raw.toInt();
      return DateTime.fromMillisecondsSinceEpoch(v < 100000000000 ? v * 1000 : v);
    }
    if (raw is String) {
      final asInt = int.tryParse(raw.trim());
      if (asInt != null) return DateTime.fromMillisecondsSinceEpoch(asInt < 100000000000 ? asInt * 1000 : asInt);
      return DateTime.tryParse(raw.trim());
    }
    return null;
  }

  static int remainingActiveSeconds(Map<String, dynamic> data, {DateTime? now}) {
    final signalTime = extractSignalTimestamp(data);
    if (signalTime == null) return maxActiveCallAgeSeconds;
    final age = (now ?? DateTime.now()).difference(signalTime).inSeconds;
    return age < 0 ? maxActiveCallAgeSeconds : (maxActiveCallAgeSeconds - age).clamp(0, maxActiveCallAgeSeconds);
  }

  static bool isCallFresh(Map<String, dynamic> data, {DateTime? now, bool allowMissingTimestamp = false}) {
    if (data['ended_at'] != null || data['endedAt'] != null) return false;
    final signalTime = extractSignalTimestamp(data);
    if (signalTime == null) return allowMissingTimestamp;
    return (now ?? DateTime.now()).difference(signalTime).inSeconds.abs() <= maxActiveCallAgeSeconds;
  }
}
