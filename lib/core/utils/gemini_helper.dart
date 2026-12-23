import 'dart:typed_data';

import '../services/cloud_functions_service.dart';

/// Compatibility facade for callers migrated to the backend Gemini secret.
class GeminiHelper {
  static Future<String?> getSupportChatResponse(
    String prompt, {
    String language = 'ml',
    List<dynamic>? conversationHistory,
  }) async {
    try {
      final result = await CloudFunctionsService.instance.askKurichiyarAi(
        '$prompt\nReply language: $language',
      );
      return result['answer']?.toString();
    } catch (_) {
      return null;
    }
  }

  static Future<String?> transcribeMalayalamAudio(
    Uint8List audioBytes, {
    String mimeType = 'audio/mp4',
  }) async {
    try {
      return await CloudFunctionsService.instance.transcribeKurichiyarAiAudio(
        audioBytes,
        mimeType: mimeType,
      );
    } catch (_) {
      return null;
    }
  }
}
