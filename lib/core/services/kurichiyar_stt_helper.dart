import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'malayalam_tts_service.dart';

/// Modular SpeechToText helper for Kurichiyar AI Voice Agent.
class KurichiyarSttHelper {
  final SpeechToText _speechToText = SpeechToText();
  bool _isInitialized = false;
  String? _selectedLocaleId;

  bool get isListening => _speechToText.isListening;
  bool get isInitialized => _isInitialized;

  /// Checks & requests runtime microphone permission.
  Future<bool> checkMicrophonePermission() async {
    final status = await Permission.microphone.status;
    if (status.isGranted) return true;
    final req = await Permission.microphone.request();
    return req.isGranted;
  }

  /// Initializes SpeechToText and selects best available locale (ml_IN > en_IN > default).
  Future<({bool success, String? error})> initStt({
    required Function(String status) onStatus,
    required Function(String error) onError,
  }) async {
    try {
      final granted = await checkMicrophonePermission();
      if (!granted) {
        return (
          success: false,
          error: 'മൈക്രോഫോൺ അനുമതി ലഭ്യമല്ല. ദയവായി സെറ്റിംഗ്സിൽ അനുമതി നൽകുക.'
        );
      }

      _isInitialized = await _speechToText.initialize(
        onStatus: (status) => onStatus(status),
        onError: (e) => onError(e.errorMsg),
        debugLogging: kDebugMode,
      );

      if (!_isInitialized) {
        return (
          success: false,
          error: 'ശബ്ദം റിക്കോർഡ് ചെയ്യുന്ന ഉപകരണം സജ്ജമല്ല (STT Init Failed).'
        );
      }

      final locales = await _speechToText.locales();
      final ml = locales.firstWhere(
        (l) => l.localeId.toLowerCase().startsWith('ml'),
        orElse: () => locales.firstWhere(
          (l) =>
              l.localeId.toLowerCase().startsWith('en_in') ||
              l.localeId.toLowerCase().startsWith('en-in'),
          orElse: () => locales.isNotEmpty
              ? locales.first
              : LocaleName('default', 'System'),
        ),
      );

      _selectedLocaleId = (ml.localeId != 'default') ? ml.localeId : null;
      return (success: true, error: null);
    } catch (e) {
      return (success: false, error: 'വോയ്‌സ് സപ്പോർട്ട് എറർ: $e');
    }
  }

  /// Stops TTS and starts STT listening with ml_IN locale & 30s timeout.
  Future<void> startListening({
    required Function(String text, bool isFinal) onResult,
    required Function(String error) onError,
  }) async {
    await MalayalamTtsService.instance.stop();
    await Future.delayed(const Duration(milliseconds: 200));

    if (!_isInitialized) {
      final res = await initStt(
        onStatus: (_) {},
        onError: (err) => onError(err),
      );
      if (!res.success) {
        onError(res.error ?? 'STT error');
        return;
      }
    }

    await _speechToText.listen(
      onResult: (result) {
        onResult(result.recognizedWords, result.finalResult);
      },
      listenOptions: SpeechListenOptions(
        localeId: _selectedLocaleId,
        partialResults: true,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 4),
        cancelOnError: false,
      ),
    );
  }

  Future<void> stopListening() async {
    await _speechToText.stop();
  }
}
