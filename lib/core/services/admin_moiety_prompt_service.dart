import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../constants/moiety_voices.dart';
import '../models/admin_moiety_prompt.dart';
import 'admin_moiety_audio_cache_service.dart';
import 'device_prompt_selector_helper.dart';
import 'realtime_moiety_prompt_stream.dart';

export '../models/admin_moiety_prompt.dart';

/// Service providing real-time "Yes Match" and "No Match" compatibility dialogues.
class AdminMoietyPromptService {
  AdminMoietyPromptService._() {
    RealtimeMoietyPromptStream.instance.initStream();
  }
  static final AdminMoietyPromptService instance = AdminMoietyPromptService._();

  void invalidateCache() {
    RealtimeMoietyPromptStream.instance.initStream();
  }

  Future<List<AdminMoietyPrompt>> fetchAllPrompts({bool forceRefresh = false}) async {
    RealtimeMoietyPromptStream.instance.initStream();
    final prompts = RealtimeMoietyPromptStream.instance.allPrompts;
    if (prompts.isNotEmpty) {
      AdminMoietyAudioCacheService.instance.pruneObsoleteCacheFiles(
        prompts.map((p) => p.text).toList(),
      );
    }
    return prompts;
  }

  /// Retrieves an admin-configured or safe fallback prompt for Yes Match vs No Match.
  Future<AdminMoietyPrompt> getPrompt({
    required bool isMatch,
    bool forceRefresh = false,
  }) async {
    final allPrompts = await fetchAllPrompts(forceRefresh: forceRefresh);
    final candidates = allPrompts.where((p) => p.isMatch == isMatch && p.isActive).toList();

    if (candidates.isNotEmpty) {
      return await DevicePromptSelectorHelper.pickPromptWithCooldownAndSeed(candidates, isMatch: isMatch);
    }

    // Offline / Local SharedPreferences Cache Fallback ("റേഞ്ച് ഇല്ലാത്തത്")
    final offlineCandidates = await _getOfflineCachedPrompts(isMatch);
    if (offlineCandidates.isNotEmpty) {
      return await DevicePromptSelectorHelper.pickPromptWithCooldownAndSeed(offlineCandidates, isMatch: isMatch);
    }

    // Safe Default Fallback
    final random = Random();
    final String fallbackText = isMatch
        ? MoietyVoices.matchVoices[random.nextInt(MoietyVoices.matchVoices.length)]
        : MoietyVoices.noMatchVoices[random.nextInt(MoietyVoices.noMatchVoices.length)];

    return AdminMoietyPrompt(
      id: 'local_ml_fallback_${DateTime.now().millisecondsSinceEpoch}',
      text: fallbackText,
      audioUrl: null,
      isMatch: isMatch,
      source: 'local_text_only',
    );
  }

  Future<List<AdminMoietyPrompt>> _getOfflineCachedPrompts(bool isMatch) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheKey = isMatch ? 'moiety_voices_yes_cache' : 'moiety_voices_no_cache';
      final jsonStr = prefs.getString(cacheKey);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final decoded = List<String>.from(jsonDecode(jsonStr));
        return decoded.map((text) => AdminMoietyPrompt(
          id: 'offline_${isMatch ? "yes" : "no"}_${text.hashCode}',
          text: text,
          audioUrl: null,
          isMatch: isMatch,
          source: 'offline_prefs_cache',
        )).toList();
      }
    } catch (_) {}
    return [];
  }
}
