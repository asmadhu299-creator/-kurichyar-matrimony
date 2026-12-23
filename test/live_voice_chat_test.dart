import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/services/malayalam_speech_service.dart';
import 'package:kurichiyar_matrimony/core/services/malayalam_tts_service.dart';
import 'package:kurichiyar_matrimony/core/services/rule_based_chatbot_service.dart';
import 'package:kurichiyar_matrimony/core/utils/gemini_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Malayalam TTS & Live Voice Conversational Tests', () {
    test('sanitizeForSpeech strips markdown, urls, emojis, and bracketed English text', () {
      const raw =
          '**നമസ്കാരം!** [Yes / No] ഇതാ നിങ്ങളുടെ വിവരങ്ങൾ: https://example.com/test (Age: 25) 🌸 ✨';
      final cleaned = MalayalamTtsService.sanitizeForSpeech(raw);

      // Should not contain markdown asterisks, brackets, parentheses, URLs or emojis
      expect(cleaned.contains('*'), isFalse);
      expect(cleaned.contains('['), isFalse);
      expect(cleaned.contains(']'), isFalse);
      expect(cleaned.contains('('), isFalse);
      expect(cleaned.contains(')'), isFalse);
      expect(cleaned.contains('http'), isFalse);
      expect(cleaned.contains('🌸'), isFalse);
      expect(cleaned.contains('✨'), isFalse);

      // Should contain clean Malayalam words
      expect(cleaned.contains('നമസ്കാരം'), isTrue);
      expect(cleaned.contains('നിങ്ങളുടെ'), isTrue);
    });

    test('findBestFemaleVoice correctly selects ml-IN female neural/enhanced voice', () {
      final mockVoices = [
        {'name': 'en-us-x-sfg#female', 'locale': 'en-US'},
        {'name': 'ml-in-x-mlc#male', 'locale': 'ml-IN'},
        {'name': 'ml-in-x-mld#female-wavenet', 'locale': 'ml-IN'},
        {'name': 'hi-in-x-hie#female', 'locale': 'hi-IN'},
      ];

      final bestVoice = MalayalamTtsService.findBestFemaleVoice(mockVoices);

      expect(bestVoice, isNotNull);
      expect(bestVoice!['locale'], 'ml-IN');
      expect(bestVoice['name'], 'ml-in-x-mld#female-wavenet');
    });

    test('findBestFemaleVoice returns null when no Malayalam voice exists', () {
      final mockVoices = [
        {'name': 'en-us-x-sfg#female', 'locale': 'en-US'},
        {'name': 'ta-in-x-taf#female', 'locale': 'ta-IN'},
      ];

      final bestVoice = MalayalamTtsService.findBestFemaleVoice(mockVoices);
      expect(bestVoice, isNull);
    });

    test('Fallback prompts user to rephrase and asks clarifying questions instead of dead-end', () {
      final bot = RuleBasedChatbotService.instance;
      
      // Unknown/ambiguous Malayalam query
      final mlFallback = bot.getResponse('ഒരു പൊതുവായ സംശയം ചോദിക്കാമോ?', language: 'ml');
      
      // Must not be a dead end
      expect(mlFallback.contains('കൃത്യമായ ഉത്തരം കണ്ടെത്താൻ കഴിഞ്ഞില്ല'), isFalse);
      
      // Must politely prompt the user to clarify and offer app choices
      expect(mlFallback.contains('തറവാട് & മാച്ചിംഗ് ആലോചനകൾ'), isTrue);
      expect(mlFallback.contains('പ്രൊഫൈൽ വിവരങ്ങൾ'), isTrue);
      expect(mlFallback.contains('ഫോൺ നമ്പർ & അഡ്മിൻ സഹായം'), isTrue);
      expect(mlFallback.contains('നിങ്ങളുടെ തറവാട്ടുപേരോ ആവശ്യമുള്ള വിവരമോ ഒന്നുകൂടി വ്യക്തമാക്കാമോ'), isTrue);

      // Unknown/ambiguous English query
      final enFallback = bot.getResponse('completely obscure inquiry xyz', language: 'en');
      expect(enFallback.contains('could not find a precise answer'), isFalse);
      expect(enFallback.contains('Tharavadu & Kinship Matching'), isTrue);
      expect(enFallback.contains('Profile & Registration'), isTrue);
      expect(enFallback.contains('Contact & Admin Support'), isTrue);
      expect(enFallback.contains('clarify what you\'re looking for'), isTrue);
    });

    test('Voice config enforces Active Noise Suppression and backend AI prompt enforces Malayalam fallback', () {
      final config = MalayalamSpeechService.instance
          .getHighSensitivityRecordConfig(isWeb: false);
      expect(config.noiseSuppress, isTrue);
      expect(config.echoCancel, isTrue);
      expect(config.autoGain, isTrue);

      expect(GeminiHelper.getSupportChatResponse, isA<Function>());
      expect(GeminiHelper.transcribeMalayalamAudio, isA<Function>());

      final backendPromptFile = File('functions/ask_kurichiyar_ai.js');
      expect(backendPromptFile.existsSync(), isTrue);
      final source = backendPromptFile.readAsStringSync();
      expect(source.contains('Use natural Malayalam'), isTrue);
      expect(source.contains('Privacy rules:'), isTrue);
      expect(source.contains('ക്ഷമിക്കണം, ഇപ്പോൾ മറുപടി നൽകാനായില്ല'), isTrue);
    });
  });
}


