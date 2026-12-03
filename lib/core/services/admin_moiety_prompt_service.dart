import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../constants/moiety_voices.dart';
import '../models/admin_moiety_prompt.dart';
import 'admin_moiety_audio_cache_service.dart';
import 'realtime_moiety_prompt_stream.dart';

export '../models/admin_moiety_prompt.dart';

/// Service providing real-time "Yes Match" and "No Match" compatibility dialogues.
class AdminMoietyPromptService {
  AdminMoietyPromptService._() {
    RealtimeMoietyPromptStream.instance.initStream();
  }
  static final AdminMoietyPromptService instance = AdminMoietyPromptService._();

  static const String _historyKey = 'admin_prompt_play_history';
  static const int _cooldownHours = 1;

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
      return await _pickWithCooldown(candidates);
    }

    // Safe Default Fallback (Yes Match vs No Match)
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

  Future<AdminMoietyPrompt> _pickWithCooldown(List<AdminMoietyPrompt> list) async {
    final random = Random();
    if (list.length == 1) return list.first;

    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now().millisecondsSinceEpoch;
      final rawHistory = prefs.getStringList(_historyKey) ?? [];

      final Map<String, int> history = {};
      for (final entry in rawHistory) {
        final parts = entry.split('|');
        if (parts.length == 2) {
          final ts = int.tryParse(parts[1]) ?? 0;
          if (now - ts < _cooldownHours * 60 * 60 * 1000) {
            history[parts[0]] = ts;
          }
        }
      }

      List<AdminMoietyPrompt> eligible = list.where((p) => !history.containsKey(p.id)).toList();
      if (eligible.isEmpty) {
        eligible = List.from(list);
        for (final item in list) {
          history.remove(item.id);
        }
      }

      eligible.shuffle(random);
      final chosen = eligible.first;

      history[chosen.id] = now;
      final updated = history.entries.map((e) => '${e.key}|${e.value}').toList();
      await prefs.setStringList(_historyKey, updated);

      return chosen;
    } catch (_) {
      return list[random.nextInt(list.length)];
    }
  }
}
