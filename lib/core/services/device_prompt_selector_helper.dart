import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/admin_moiety_prompt.dart';

/// Helper handling per-device installation IDs, seed generation, and no-immediate-repeat prompt selection.
class DevicePromptSelectorHelper {
  DevicePromptSelectorHelper._();

  static const String _deviceIdKey = 'moiety_device_installation_id';
  static const String _historyYesKey = 'admin_prompt_history_yes';
  static const String _historyNoKey = 'admin_prompt_history_no';

  /// Retrieves or generates a unique per-device / per-installation identifier.
  static Future<String> getInstallationDeviceId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? id = prefs.getString(_deviceIdKey);
      if (id == null || id.isEmpty) {
        final rand = Random();
        id = 'inst_${DateTime.now().microsecondsSinceEpoch}_${rand.nextInt(999999)}';
        await prefs.setString(_deviceIdKey, id);
      }
      return id;
    } catch (_) {
      return 'inst_fallback_${DateTime.now().microsecondsSinceEpoch}';
    }
  }

  /// Picks a prompt ensuring no immediate repeats and unique per-device seed for 10+ concurrent devices.
  static Future<AdminMoietyPrompt> pickPromptWithCooldownAndSeed(
    List<AdminMoietyPrompt> candidates, {
    required bool isMatch,
  }) async {
    if (candidates.length == 1) return candidates.first;

    final deviceId = await getInstallationDeviceId();
    final prefs = await SharedPreferences.getInstance();
    final historyKey = isMatch ? _historyYesKey : _historyNoKey;

    final playedSet = (prefs.getStringList(historyKey) ?? []).toSet();

    // Filter out recently played prompt texts
    List<AdminMoietyPrompt> eligible = candidates.where((p) => !playedSet.contains(p.text)).toList();

    // Reset history if all candidates in this category have been played once
    if (eligible.isEmpty) {
      debugPrint('[DevicePromptSelectorHelper] Cycle reset for category (${isMatch ? "YES" : "NO"}).');
      playedSet.clear();
      eligible = List.from(candidates);
    }

    // Derive per-device unique random seed
    int deviceHash = 0;
    for (int i = 0; i < deviceId.length; i++) {
      deviceHash = deviceId.codeUnitAt(i) + ((deviceHash << 5) - deviceHash);
    }
    final int seed = DateTime.now().microsecondsSinceEpoch + deviceHash.abs();
    final random = Random(seed);

    // Shuffle and pick
    final shuffled = List<AdminMoietyPrompt>.from(eligible)..shuffle(random);
    final chosen = shuffled.first;

    // Record played prompt text in history
    playedSet.add(chosen.text);
    await prefs.setStringList(historyKey, playedSet.toList());

    return chosen;
  }
}
