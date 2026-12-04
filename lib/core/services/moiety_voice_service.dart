import 'package:flutter/foundation.dart';
import '../widgets/voiceover_player.dart';
import 'admin_moiety_audio_cache_service.dart';
import 'admin_moiety_prompt_service.dart';

/// Kurichiyar Moiety Voice Prompt Service integrating with VoiceoverPlayer & TTS.
class MoietyVoiceService {
  MoietyVoiceService._();
  static final MoietyVoiceService instance = MoietyVoiceService._();

  /// Returns a Yes Match prompt asynchronously from AdminMoietyPromptService.
  Future<String> getMatchVoicePrompt() async {
    final prompt = await AdminMoietyPromptService.instance.getPrompt(isMatch: true);
    return prompt.text;
  }

  /// Returns a No Match prompt asynchronously from AdminMoietyPromptService.
  Future<String> getNoMatchVoicePrompt() async {
    final prompt = await AdminMoietyPromptService.instance.getPrompt(isMatch: false);
    return prompt.text;
  }

  /// Static convenience helpers for voice announcements.
  static String getMatchVoice() =>
      "സന്തോഷവാർത്ത! ബന്ധുവും പന്തിയും തമ്മിൽ സൂപ്പർ പൊരുത്തം. ധൈര്യമായി മുന്നോട്ട് പോകാം!";

  static String getNoMatchVoice() =>
      "ക്ഷമിക്കണം, ഇത് നോ മാച്ച് ആണ്! ഇരുവരും ഒരേ കൂട്ടത്തിൽ പെട്ടവരായതിനാൽ വിവാഹം അനുവദനീയമല്ല.";

  static Future<void> speakVoice([String? text]) async {
    try {
      final textToSpeak = (text != null && text.isNotEmpty)
          ? text
          : await instance.getMatchVoicePrompt();
      await VoiceoverPlayer.instance.speak(textToSpeak);
    } catch (e) {
      debugPrint('[MoietyVoiceService] speakVoice error: $e');
    }
  }

  Future<AdminMoietyPrompt> getAdminPrompt({
    required bool isMatch,
    bool forceRefresh = false,
  }) async {
    return AdminMoietyPromptService.instance.getPrompt(
      isMatch: isMatch,
      forceRefresh: forceRefresh,
    );
  }

  Future<String?> getCachedAudioPath(String promptText) async {
    try {
      return await AdminMoietyAudioCacheService.instance.getCachedAudioPath(promptText);
    } catch (e) {
      debugPrint('[MoietyVoiceService] Error resolving cached audio path: $e');
      return null;
    }
  }

  Future<void> speakCompatibilityVoice({
    required bool isMatch,
    String? customText,
    VoidCallback? onStart,
    VoidCallback? onComplete,
    VoidCallback? onError,
  }) async {
    try {
      final textToSpeak = customText ??
          (isMatch ? await getMatchVoicePrompt() : await getNoMatchVoicePrompt());
      VoiceoverPlayer.instance.setHandlers(
        onStart: () => onStart?.call(),
        onComplete: () => onComplete?.call(),
        onError: () => onError?.call(),
      );
      await VoiceoverPlayer.instance.speak(textToSpeak);
    } catch (e) {
      debugPrint('[MoietyVoiceService] speakCompatibilityVoice error: $e');
      onError?.call();
    }
  }

  Future<void> stop() async {
    try {
      await VoiceoverPlayer.instance.stop();
    } catch (e) {
      debugPrint('[MoietyVoiceService] stop error: $e');
    }
  }
}
