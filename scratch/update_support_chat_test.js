const fs = require('fs');

const path = 'test/support_chat_assistant_test.dart';
let testCode = fs.readFileSync(path, 'utf8');

if (!testCode.includes('import \'package:kurichiyar_matrimony/features/support/user_support_chat_screen.dart\';')) {
  testCode = "import 'package:kurichiyar_matrimony/features/support/user_support_chat_screen.dart';\n" + testCode;
}

const newGroup = `
  group('Two-Way Live Conversational Voice Mode & Noise Cancellation Tests', () {
    test('MalayalamTtsService sanitizes markdown, URLs and annotations for natural speech', () {
      final input = '**നമസ്കാരം**! [കാണുക](https://example.com) • (Yes) കുറിച്ച്യർ മാട്രിമോണി 😊';
      final clean = MalayalamTtsService.sanitizeForSpeech(input);
      expect(clean.contains('https'), isFalse);
      expect(clean.contains('*'), isFalse);
      expect(clean.contains('('), isFalse);
      expect(clean.contains('['), isFalse);
      expect(clean.contains('നമസ്കാരം'), isTrue);
      expect(clean.contains('കുറിച്ച്യർ മാട്രിമോണി'), isTrue);
    });

    test('Malayalam female voice selection prioritizes ml-IN female profiles', () {
      final mockVoices = [
        {'name': 'en-us-x-sfg#male', 'locale': 'en-US', 'gender': 'male'},
        {'name': 'ml-in-x-mlm#male', 'locale': 'ml-IN', 'gender': 'male'},
        {'name': 'ml-in-x-mlf#female', 'locale': 'ml-IN', 'gender': 'female'},
      ];
      final best = MalayalamTtsService.findBestFemaleVoice(mockVoices);
      expect(best != null, isTrue);
      expect(best!['name'], 'ml-in-x-mlf#female');
      expect(best['locale'], 'ml-IN');
    });

    test('LiveVoiceState covers all turn-taking phases', () {
      expect(LiveVoiceState.values.contains(LiveVoiceState.off), isTrue);
      expect(LiveVoiceState.values.contains(LiveVoiceState.listening), isTrue);
      expect(LiveVoiceState.values.contains(LiveVoiceState.transcribing), isTrue);
      expect(LiveVoiceState.values.contains(LiveVoiceState.thinking), isTrue);
      expect(LiveVoiceState.values.contains(LiveVoiceState.speaking), isTrue);
    });
  });
}
`;

testCode = testCode.replace(/\}\s*$/, newGroup);
fs.writeFileSync(path, testCode, 'utf8');
console.log('Updated test/support_chat_assistant_test.dart');

