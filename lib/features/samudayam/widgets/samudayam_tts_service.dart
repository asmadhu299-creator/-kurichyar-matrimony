import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Service for speaking Tharavadu names via Malayalam TTS (`ml-IN`).
class SamudayamTtsService {
  SamudayamTtsService._();
  static final SamudayamTtsService instance = SamudayamTtsService._();

  FlutterTts? _tts;
  String? _currentlySpeakingName;

  String? get currentlySpeakingName => _currentlySpeakingName;

  Future<void> init() async {
    if (_tts != null) return;
    try {
      _tts = FlutterTts();
      await _tts!.setLanguage('ml-IN');
      await _tts!.setSpeechRate(0.45);
      await _tts!.setVolume(1.0);
      await _tts!.setPitch(1.0);
      _tts!.setCompletionHandler(() {
        _currentlySpeakingName = null;
      });
      _tts!.setErrorHandler((_) {
        _currentlySpeakingName = null;
      });
    } catch (e) {
      debugPrint('[SamudayamTtsService] TTS init note: $e');
    }
  }

  Future<void> speakTharavaduName(String nameMl, VoidCallback onStateChanged) async {
    final cleanName = nameMl.trim();
    if (cleanName.isEmpty) return;
    await init();

    try {
      if (_currentlySpeakingName == cleanName) {
        await _tts?.stop();
        _currentlySpeakingName = null;
        onStateChanged();
        return;
      }

      await _tts?.stop();
      _currentlySpeakingName = cleanName;
      onStateChanged();

      await _tts?.speak(cleanName);
    } catch (e) {
      debugPrint('[SamudayamTtsService] Speak note: $e');
      _currentlySpeakingName = null;
      onStateChanged();
    }
  }

  Future<void> stop() async {
    try {
      await _tts?.stop();
    } catch (_) {}
    _currentlySpeakingName = null;
  }
}
