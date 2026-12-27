import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SecurityTickerService extends ChangeNotifier {
  static final SecurityTickerService instance = SecurityTickerService._();
  SecurityTickerService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  StreamSubscription? _subscription;

  String text =
      '🛡️ കുറിച്ച്യർ മാട്രിമോണി AI സെക്യൂരിറ്റി - സുരക്ഷിത പ്ലാറ്റ്ഫോം';
  Color bgColor = const Color(0xFF00104A);
  Color textColor = const Color(0xFF00FFCC);
  bool isEnabled = true;
  int speedSeconds = 20;

  void init() {
    fetchSettings();
    _subscribe();
  }

  Color _parseColor(String? hex, Color fallback) {
    if (hex == null || hex.isEmpty) return fallback;
    try {
      String clean = hex.replaceAll('#', '').trim();
      if (clean.length == 6) clean = 'FF$clean';
      if (clean.length == 8) return Color(int.parse('0x$clean'));
    } catch (_) {}
    return fallback;
  }

  void _applyDocs(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final Map<String, String> map = {};
    for (final doc in docs) {
      final data = doc.data();
      final key = data['key']?.toString() ?? doc.id;
      final value = data['value']?.toString() ?? '';
      map[key] = value;
    }

    if (map.containsKey('security_ticker_text') &&
        map['security_ticker_text']!.isNotEmpty) {
      text = map['security_ticker_text']!;
    }
    if (map.containsKey('security_ticker_bg_color')) {
      bgColor = _parseColor(
        map['security_ticker_bg_color'],
        const Color(0xFF00104A),
      );
    }
    if (map.containsKey('security_ticker_text_color')) {
      textColor = _parseColor(
        map['security_ticker_text_color'],
        const Color(0xFF00FFCC),
      );
    }
    if (map.containsKey('security_ticker_enabled')) {
      isEnabled = map['security_ticker_enabled']?.toLowerCase() != 'false';
    }
    if (map.containsKey('security_ticker_speed')) {
      speedSeconds = int.tryParse(map['security_ticker_speed']!) ?? 20;
    }
    notifyListeners();
  }

  Future<void> fetchSettings() async {
    try {
      final snap = await _firestore.collection('admin_app_settings').get();
      _applyDocs(snap.docs);
    } catch (e) {
      debugPrint('Error fetching security ticker settings: $e');
    }
  }

  void _subscribe() {
    _subscription?.cancel();
    _subscription = _firestore
        .collection('admin_app_settings')
        .snapshots()
        .listen((snapshot) {
      _applyDocs(snapshot.docs);
    }, onError: (err) {
      debugPrint('[SecurityTickerService] Stream error: $err');
    });
  }

  Future<void> saveSettings({
    required String newText,
    required String newBgColorHex,
    required String newTextColorHex,
    required bool newIsEnabled,
    required int newSpeed,
  }) async {
    final updates = [
      {'key': 'security_ticker_text', 'value': newText},
      {'key': 'security_ticker_bg_color', 'value': newBgColorHex},
      {'key': 'security_ticker_text_color', 'value': newTextColorHex},
      {'key': 'security_ticker_enabled', 'value': newIsEnabled.toString()},
      {'key': 'security_ticker_speed', 'value': newSpeed.toString()},
    ];

    for (final u in updates) {
      final key = u['key']!;
      await _firestore.collection('admin_app_settings').doc(key).set({
        'key': key,
        'value': u['value'],
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    text = newText;
    bgColor = _parseColor(newBgColorHex, bgColor);
    textColor = _parseColor(newTextColorHex, textColor);
    isEnabled = newIsEnabled;
    speedSeconds = newSpeed;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
