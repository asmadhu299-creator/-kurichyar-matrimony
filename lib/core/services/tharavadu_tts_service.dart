import 'package:flutter/foundation.dart';
import 'malayalam_tts_service.dart';

/// Shared TTS coordinator for speaking Kurichiyar tharavadu names in `ml-IN`.
/// Reuses [MalayalamTtsService] (`flutter_tts`) on Android and Flutter Web.
class TharavaduTtsService {
  TharavaduTtsService._();
  static final TharavaduTtsService instance = TharavaduTtsService._();

  final ValueNotifier<String?> activeKey = ValueNotifier<String?>(null);

  Future<void> toggleSpeak({
    required String key,
    required String textMl,
  }) async {
    final clean = textMl.trim();
    if (clean.isEmpty) return;

    if (activeKey.value == key) {
      await stop();
      return;
    }

    await MalayalamTtsService.instance.stop();
    activeKey.value = key;
    await MalayalamTtsService.instance.speakWithCompletion(
      clean,
      onComplete: () {
        if (activeKey.value == key) {
          activeKey.value = null;
        }
      },
    );
  }

  Future<void> stop() async {
    activeKey.value = null;
    await MalayalamTtsService.instance.stop();
  }
}
