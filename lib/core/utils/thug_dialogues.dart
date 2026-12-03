import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Real-time Malayalam thug dialogues and compatibility prompts with safe default fallbacks.
class ThugDialogues {
  static const List<String> fallbackYes = [
    'ആചാരവും നെറിയും ഒത്തുചേർന്നു, ഇനി അമ്പും വില്ലുമെടുത്ത് കല്യാണത്തിന് റെഡിയായിക്കോ!',
    'തറവാട്ടു പൊരുത്തം 100% പക്കാ! സമുദായത്തിന്റെ അന്തസ്സ് ഉയർത്തിപ്പിടിക്കുന്ന മാച്ച്.',
    'ചരിത്രം കുറിക്കാൻ പോകുന്ന പുതിയൊരു കുടുംബം ഇവിടെ പിറവിയെടുക്കുകയാണ്!',
  ];

  static const List<String> fallbackNo = [
    'മാതൃഗോത്രം ഒന്നായതിനാൽ ഒരേ ഗോത്രത്തിൽ പെട്ടവർക്ക് വിവാഹം അനുവദനീയമല്ല.',
    'ആചാരപ്രകാരം ഈ ബന്ധം അസാധുവാണ്. സമുദായ നിയമം പാലിക്കുക.',
    'ഇതൊരു ചേർച്ചയല്ല. വേറൊരു പൊരുത്തം അന്വേഷിക്കുക.',
  ];

  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _streamSubscription;

  /// Listens to real-time `snapshots()` from Firestore `thug_dialogues` collection.
  static void syncDialoguesFromCloud() {
    _streamSubscription?.cancel();
    try {
      _streamSubscription = FirebaseFirestore.instance
          .collection('thug_dialogues')
          .snapshots()
          .listen((snap) async {
        if (snap.docs.isEmpty) return;
        final List<String> yesList = [];
        final List<String> noList = [];

        for (final doc in snap.docs) {
          final row = doc.data();
          final text = (row['dialogue_text'] ?? row['text'] ?? row['prompt'] ?? '').toString().trim();
          if (text.isEmpty) continue;

          final category = (row['category'] ?? row['type'] ?? 'MATCH').toString().toUpperCase();
          if (category.contains('NO') || category.contains('MISMATCH') || category.contains('FAIL')) {
            noList.add(text);
          } else {
            yesList.add(text);
          }
        }

        final prefs = await SharedPreferences.getInstance();
        if (yesList.isNotEmpty) {
          await prefs.setString('thug_dialogues_yes_cache', jsonEncode(yesList));
        }
        if (noList.isNotEmpty) {
          await prefs.setString('thug_dialogues_no_cache', jsonEncode(noList));
        }
        debugPrint('[ThugDialogues] Realtime dialogues synced: ${yesList.length} YES, ${noList.length} NO');
      }, onError: (e) {
        debugPrint('[ThugDialogues] Stream error: $e');
      });
    } catch (e) {
      debugPrint('[ThugDialogues] Init error: $e');
    }
  }

  /// Selects a randomized dialogue text based on compatibility result.
  static Future<String> getDailyDialogue(bool isCompatible, String deviceId) async {
    List<String> currentPool = isCompatible ? fallbackYes : fallbackNo;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheKey = isCompatible ? 'thug_dialogues_yes_cache' : 'thug_dialogues_no_cache';
      final cachedStr = prefs.getString(cacheKey);

      if (cachedStr != null) {
        final decoded = List<String>.from(jsonDecode(cachedStr));
        if (decoded.isNotEmpty) currentPool = decoded;
      }
    } catch (_) {}

    int deviceHash = 0;
    for (int i = 0; i < deviceId.length; i++) {
      deviceHash = deviceId.codeUnitAt(i) + ((deviceHash << 5) - deviceHash);
    }
    final seed = DateTime.now().microsecondsSinceEpoch + deviceHash.abs();
    final random = math.Random(seed);

    final shuffled = List<String>.from(currentPool)..shuffle(random);
    return shuffled.first;
  }
}
