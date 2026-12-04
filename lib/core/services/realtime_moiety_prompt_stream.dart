import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/admin_moiety_prompt.dart';
import 'moiety_prompt_parser_helper.dart';

/// Listens to live Firestore `snapshots()` streams for "Yes Match" and "No Match" dialogues.
class RealtimeMoietyPromptStream extends ChangeNotifier {
  RealtimeMoietyPromptStream._();
  static final RealtimeMoietyPromptStream instance = RealtimeMoietyPromptStream._();

  final List<StreamSubscription> _subscriptions = [];
  final Map<String, List<AdminMoietyPrompt>> _promptsBySource = {};
  bool _isListening = false;

  List<AdminMoietyPrompt> get allPrompts {
    final List<AdminMoietyPrompt> combined = [];
    final Set<String> seenTexts = {};
    for (final list in _promptsBySource.values) {
      for (final p in list) {
        if (!seenTexts.contains(p.text)) {
          seenTexts.add(p.text);
          combined.add(p);
        }
      }
    }
    return combined;
  }

  /// Starts streaming Firestore dialogues from all admin collections via `snapshots()`.
  void initStream() {
    if (_isListening) return;
    _isListening = true;

    final db = FirebaseFirestore.instance;

    // 1. Primary Document: `app_settings/moiety_voices` (Moiety Voice Manager Tab in Admin Page)
    _subscriptions.add(
      db.doc('app_settings/moiety_voices').snapshots().listen((doc) {
        if (doc.exists && doc.data() != null) {
          final List<AdminMoietyPrompt> parsed = [];
          MoietyPromptParserHelper.extractFromAppSettingsMap(doc.id, doc.data()!, parsed);
          _promptsBySource['app_settings'] = parsed;
          _persistToLocalCache(parsed);
          notifyListeners();
          debugPrint('[RealtimeMoietyPromptStream] Live app_settings/moiety_voices updated: ${parsed.length} items');
        }
      }, onError: (e) => debugPrint('[RealtimeMoietyPromptStream] app_settings stream error: $e')),
    );

    // 2. Collection: `moiety_voice_prompts`
    _listenCollection(db.collection('moiety_voice_prompts').limit(100), 'moiety_voice_prompts');

    // 3. Collection: `moiety_dialogues`
    _listenCollection(db.collection('moiety_dialogues').limit(100), 'moiety_dialogues');

    // 4. Collection: `match_audio_pool`
    _listenCollection(db.collection('match_audio_pool').limit(100), 'match_audio_pool');

    // 5. Document: `system_config/moiety_dialogues`
    _subscriptions.add(
      db.collection('system_config').doc('moiety_dialogues').snapshots().listen((doc) {
        if (doc.exists && doc.data() != null) {
          final List<AdminMoietyPrompt> parsed = [];
          MoietyPromptParserHelper.extractFromConfigMap(doc.id, doc.data()!, parsed);
          _promptsBySource['system_config'] = parsed;
          notifyListeners();
        }
      }, onError: (e) => debugPrint('[RealtimeMoietyPromptStream] system_config stream error: $e')),
    );
  }

  void _listenCollection(Query<Map<String, dynamic>> query, String sourceKey) {
    _subscriptions.add(
      query.snapshots().listen((snap) {
        _promptsBySource[sourceKey] = MoietyPromptParserHelper.parseQueryDocs(snap.docs, source: sourceKey);
        notifyListeners();
      }, onError: (e) => debugPrint('[RealtimeMoietyPromptStream] $sourceKey stream error: $e')),
    );
  }

  Future<void> _persistToLocalCache(List<AdminMoietyPrompt> prompts) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final yes = prompts.where((p) => p.isMatch).map((p) => p.text).toList();
      final no = prompts.where((p) => !p.isMatch).map((p) => p.text).toList();
      if (yes.isNotEmpty) await prefs.setString('moiety_voices_yes_cache', jsonEncode(yes));
      if (no.isNotEmpty) await prefs.setString('moiety_voices_no_cache', jsonEncode(no));
    } catch (_) {}
  }

  /// Cancels all active Firestore stream subscriptions.
  void stopStream() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    _isListening = false;
  }
}
