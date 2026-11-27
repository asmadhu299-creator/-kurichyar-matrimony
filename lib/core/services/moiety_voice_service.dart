import 'dart:math';
import 'package:flutter/foundation.dart';
import '../../constants/moiety_voices.dart';
import '../widgets/voiceover_player.dart';
import 'admin_moiety_audio_cache_service.dart';
import 'admin_moiety_prompt_service.dart';

/// Kurichiyar Moiety Voice Prompt Service
///
/// Provides random or indexed voice prompt texts and integrates with
/// audio playback/caching for clan compatibility (Match vs No-Match).
class MoietyVoiceService {
  MoietyVoiceService._();
  /// Singleton instance
  static final MoietyVoiceService instance = MoietyVoiceService._();

  final Random _random = Random();

  /// Returns a random match announcement voice prompt in Malayalam.
  String getRandomMatchVoicePrompt() {
    if (MoietyVoices.matchVoices.isEmpty) {
      return "പൊരുത്തം പരിശോധന വിജയം! കുറിച്ച്യർ ആചാരപ്രകാരം വിവാഹം അനുവദനീയമാണ്.";
    }
    return MoietyVoices.matchVoices[_random.nextInt(MoietyVoices.matchVoices.length)];
  }

  /// Returns a random no-match announcement voice prompt in Malayalam.
  String getRandomNoMatchVoicePrompt() {
    if (MoietyVoices.noMatchVoices.isEmpty) {
      return "ക്ഷമിക്കണം, സമുദായ ആചാരപ്രകാരം ഇരുവരും ഒരേ ശാഖയിൽ പെട്ടവരായതിനാൽ വിവാഹം അനുവദനീയമല്ല.";
    }
    return MoietyVoices.noMatchVoices[_random.nextInt(MoietyVoices.noMatchVoices.length)];
  }

  /// Returns a voice prompt text based on compatibility result.
  String getVoicePromptForCompatibility({required bool isMatch}) {
    return isMatch ? getRandomMatchVoicePrompt() : getRandomNoMatchVoicePrompt();
  }

  /// Static convenience helpers for voice announcements
  static String getMatchVoice() => instance.getRandomMatchVoicePrompt();

  static String getNoMatchVoice() => instance.getRandomNoMatchVoicePrompt();

  static Future<void> speakVoice([String? text]) async {
    try {
      final textToSpeak = (text != null && text.isNotEmpty)
          ? text
          : instance.getRandomMatchVoicePrompt();
      await VoiceoverPlayer.instance.speak(textToSpeak);
    } catch (e) {
      debugPrint('[MoietyVoiceService] speakVoice error: $e');
    }
  }


  /// Fetches an admin-configured or fallback prompt from Firestore
  /// with automatic 2-hour rotation cooldown.
  Future<AdminMoietyPrompt> getAdminPrompt({
    required bool isMatch,
    bool forceRefresh = false,
  }) async {
    return AdminMoietyPromptService.instance.getPrompt(
      isMatch: isMatch,
      forceRefresh: forceRefresh,
    );
  }

  /// Resolves cached audio file path for a prompt if available.
  Future<String?> getCachedAudioPath(String promptText) async {
    try {
      return await AdminMoietyAudioCacheService.instance.getCachedAudioPath(promptText);
    } catch (e) {
      debugPrint('[MoietyVoiceService] Error resolving cached audio path: $e');
      return null;
    }
  }

  /// Plays or speaks the compatibility announcement using VoiceoverPlayer
  /// with Google Translate natural Malayalam TTS and native offline fallback.
  Future<void> speakCompatibilityVoice({
    required bool isMatch,
    String? customText,
    VoidCallback? onStart,
    VoidCallback? onComplete,
    VoidCallback? onError,
  }) async {
    try {
      final textToSpeak = customText ?? getVoicePromptForCompatibility(isMatch: isMatch);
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

  /// Stops any ongoing voiceover or audio speech.
  Future<void> stop() async {
    try {
      await VoiceoverPlayer.instance.stop();
    } catch (e) {
      debugPrint('[MoietyVoiceService] stop error: $e');
    }
  }
}
