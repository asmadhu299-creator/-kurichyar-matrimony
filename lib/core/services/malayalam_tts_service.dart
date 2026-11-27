import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Centralized Text-to-Speech (TTS) helper configured for natural Malayalam
/// female voice output (ml-IN locale, female voice profile, tuned feminine pitch & rate).
class MalayalamTtsService {
  MalayalamTtsService._();
  static final MalayalamTtsService instance = MalayalamTtsService._();

  final FlutterTts _flutterTts = FlutterTts();
  bool _isInitialized = false;
  bool _isPlaying = false;
  VoidCallback? _onSpeechFinished;
  Timer? _completionFallbackTimer;

  bool get isPlaying => _isPlaying;

  /// Sanitize text for clear, fluent Malayalam speech:
  /// Strips markdown characters, URLs, emojis, and parenthetical/bracketed UI annotations.
  static String sanitizeForSpeech(String text) {
    if (text.trim().isEmpty) return '';
    return text
        .replaceAll(RegExp(r'[*#_`~>•]'), ' ')
        .replaceAll(RegExp(r'https?://\S+'), ' ')
        .replaceAll(RegExp(r'\([^\)]*\)'), ' ') // remove (Yes), (No), (Age)
        .replaceAll(RegExp(r'\[[^\]]*\]'), ' ') // remove [Yes / No]
        .replaceAll(
          RegExp(r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}]', unicode: true),
          ' ',
        ) // emojis & symbols
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Score and select the best Malayalam female voice profile from device voices.
  static Map<String, String>? findBestFemaleVoice(List<dynamic>? voices) {
    if (voices == null || voices.isEmpty) return null;

    final mlVoices = voices.where((v) {
      if (v is! Map) return false;
      final locale = (v['locale'] ?? '').toString().toLowerCase();
      return locale == 'ml-in' || locale == 'ml_in' || locale.startsWith('ml');
    }).toList();

    if (mlVoices.isEmpty) return null;

    mlVoices.sort((a, b) {
      final mapA = Map<String, dynamic>.from(a as Map);
      final mapB = Map<String, dynamic>.from(b as Map);

      final nameA = (mapA['name'] ?? '').toString().toLowerCase();
      final genderA = (mapA['gender'] ?? '').toString().toLowerCase();
      final nameB = (mapB['name'] ?? '').toString().toLowerCase();
      final genderB = (mapB['gender'] ?? '').toString().toLowerCase();

      int scoreA = 0;
      int scoreB = 0;

      // Female preference: Google TTS uses 'mlf' for Malayalam Female; also matches 'female', 'woman'
      if (genderA.contains('female') ||
          nameA.contains('female') ||
          nameA.contains('mlf') ||
          nameA.contains('woman') ||
          nameA.contains('f0')) {
        scoreA += 20;
      }
      if (genderB.contains('female') ||
          nameB.contains('female') ||
          nameB.contains('mlf') ||
          nameB.contains('woman') ||
          nameB.contains('f0')) {
        scoreB += 20;
      }

      // Quality preference: neural / wavenet / enhanced / network
      if (nameA.contains('network') ||
          nameA.contains('wavenet') ||
          nameA.contains('enhanced') ||
          nameA.contains('neural')) {
        scoreA += 5;
      }
      if (nameB.contains('network') ||
          nameB.contains('wavenet') ||
          nameB.contains('enhanced') ||
          nameB.contains('neural')) {
        scoreB += 5;
      }

      return scoreB.compareTo(scoreA);
    });

    final top = Map<String, dynamic>.from(mlVoices.first as Map);
    return {
      'name': top['name']?.toString() ?? '',
      'locale': top['locale']?.toString() ?? 'ml-IN',
    };
  }

  /// Initializes the Malayalam female voice locale and pitch
  Future<void> init() async {
    if (_isInitialized) return;
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        await _flutterTts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
            IosTextToSpeechAudioCategoryOptions.mixWithOthers,
          ],
          IosTextToSpeechAudioMode.defaultMode,
        );
      }

      // Force Malayalam (India) locale for TTS
      await _flutterTts.setLanguage("ml-IN");
      await _flutterTts.setSpeechRate(0.5); // Slow down slightly for clarity if needed
      await _flutterTts.setPitch(1.15); // Higher pitch for clear feminine timbre
      await _flutterTts.setVolume(1.0);

      // Select ml-IN voice engine explicitly (prefer Google TTS on Android for highest quality Malayalam)
      try {
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
          final dynamic engines = await _flutterTts.getEngines;
          if (engines is List) {
            final googleEngine = engines.firstWhere(
              (e) => e.toString().toLowerCase().contains('com.google.android.tts'),
              orElse: () => null,
            );
            if (googleEngine != null) {
              await _flutterTts.setEngine(googleEngine.toString());
              debugPrint('MalayalamTtsService: Selected voice engine: $googleEngine');
            }
          }
        }
      } catch (e) {
        debugPrint('MalayalamTtsService: Note selecting voice engine: $e');
      }

      // Optionally check if female or specific Malayalam voice is available
      final dynamic voices = await _flutterTts.getVoices;
      final bestVoice = findBestFemaleVoice(voices is List ? voices : null);
      if (bestVoice != null && bestVoice['name']!.isNotEmpty) {
        await _flutterTts.setVoice(bestVoice);
        debugPrint(
          'MalayalamTtsService: Explicitly selected ml-IN voice: ${bestVoice['name']} (${bestVoice['locale']})',
        );
      }

      _flutterTts.setStartHandler(() {
        _isPlaying = true;
      });
      _flutterTts.setCompletionHandler(() {
        _isPlaying = false;
        _completionFallbackTimer?.cancel();
        final cb = _onSpeechFinished;
        _onSpeechFinished = null;
        cb?.call();
      });
      _flutterTts.setErrorHandler((msg) {
        _isPlaying = false;
        _completionFallbackTimer?.cancel();
        final cb = _onSpeechFinished;
        _onSpeechFinished = null;
        cb?.call();
        debugPrint('MalayalamTtsService error: $msg');
      });

      _isInitialized = true;
    } catch (e) {
      debugPrint('MalayalamTtsService init error: $e');
    }
  }

  /// Speaks the given text in a natural Malayalam woman's voice
  Future<void> speak(String text) async {
    final clean = sanitizeForSpeech(text);
    if (clean.isEmpty) return;

    try {
      await stop();
      if (!_isInitialized) {
        await init();
      }

      // Re-assert Malayalam (India) locale and rate before speaking
      await _flutterTts.setLanguage("ml-IN");
      await _flutterTts.setSpeechRate(0.5); // Slow down slightly for clarity if needed
      await _flutterTts.setPitch(1.15);
      await _flutterTts.setVolume(1.0);

      _isPlaying = true;
      await _flutterTts.speak(clean);
    } catch (e) {
      _isPlaying = false;
      debugPrint('MalayalamTtsService speak error: $e');
    }
  }

  /// Speaks the text and invokes [onComplete] when speech finishes,
  /// with an automated safety fallback timer in case platform events are swallowed.
  Future<void> speakWithCompletion(String text, {VoidCallback? onComplete}) async {
    final clean = sanitizeForSpeech(text);
    if (clean.isEmpty) {
      onComplete?.call();
      return;
    }

    _completionFallbackTimer?.cancel();
    _onSpeechFinished = onComplete;
    await speak(clean);

    final words = clean.split(RegExp(r'\s+')).length;
    final estimatedSeconds = (words / 2.0).ceil().clamp(3, 40);
    _completionFallbackTimer = Timer(Duration(seconds: estimatedSeconds + 1), () {
      if (_isPlaying) {
        _isPlaying = false;
        final cb = _onSpeechFinished;
        _onSpeechFinished = null;
        cb?.call();
      }
    });
  }

  /// Stops current speech
  Future<void> stop() async {
    _isPlaying = false;
    _completionFallbackTimer?.cancel();
    _onSpeechFinished = null;
    try {
      await _flutterTts.stop();
    } catch (_) {}
  }
}
