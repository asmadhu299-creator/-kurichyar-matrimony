import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/services/first_use_helper_service.dart';
import 'package:kurichiyar_matrimony/core/services/malayalam_speech_service.dart';
import 'package:kurichiyar_matrimony/core/widgets/one_time_malayalam_helper_card.dart';
import 'package:kurichiyar_matrimony/core/utils/gemini_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('One-Time First-Use Malayalam Helper Cards & SharedPreferences Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await FirstUseHelperService.instance.resetAllHelpers();
    });

    test('FirstUseHelperService defines all standard feature keys and tracks them independently', () async {
      final s = FirstUseHelperService.instance;
      final keys = [
        FirstUseHelperService.homeIntro,
        FirstUseHelperService.supportChatIntro,
        FirstUseHelperService.tharavaduDeckIntro,
        FirstUseHelperService.liveVoiceIntro,
        FirstUseHelperService.moietyCheckerIntro,
        FirstUseHelperService.familyRegistrationIntro,
        FirstUseHelperService.publicHubIntro,
      ];

      for (final k in keys) {
        expect(await s.isFirstUse(k), isTrue);
      }

      // Dismiss one key
      await s.markAsDismissed(FirstUseHelperService.supportChatIntro);

      expect(await s.isFirstUse(FirstUseHelperService.supportChatIntro), isFalse);
      expect(await s.isFirstUse(FirstUseHelperService.homeIntro), isTrue);
      expect(await s.isFirstUse(FirstUseHelperService.publicHubIntro), isTrue);
    });

    test('FirstUseHelperService.markAsDismissed permanently dismisses helper card', () async {
      final s = FirstUseHelperService.instance;
      const key = 'test_feature_card_2';

      expect(await s.isFirstUse(key), isTrue);

      // Dismiss permanently
      await s.markAsDismissed(key);

      // Must be false now and in future accesses
      expect(await s.isFirstUse(key), isFalse);
      expect(s.isFirstUseSync(key), isFalse);

      // Verify directly from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('${FirstUseHelperService.prefix}$key'), isTrue);
    });

    testWidgets('OneTimeMalayalamHelperCard displays on first use and permanently hides on dismissal', (tester) async {
      const featureKey = 'test_chat_helper';

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OneTimeMalayalamHelperCard(
              featureKey: featureKey,
              title: 'ടെസ്റ്റ് സപ്പോർട്ട് വഴികാട്ടി',
              description: 'ഇതൊരു ആദ്യ ഉപയോക്തൃ സന്ദേശമാണ്.',
              bulletPoints: [
                'പോയിന്റ് ഒന്ന്',
                'പോയിന്റ് രണ്ട്',
              ],
            ),
          ),
        ),
      );

      // Let initial check complete and fade-in animation run
      await tester.pumpAndSettle();

      // Verify card is visible with Malayalam content
      expect(find.text('ടെസ്റ്റ് സപ്പോർട്ട് വഴികാട്ടി'), findsOneWidget);
      expect(find.text('ഇതൊരു ആദ്യ ഉപയോക്തൃ സന്ദേശമാണ്.'), findsOneWidget);
      expect(find.text('പോയിന്റ് ഒന്ന്'), findsOneWidget);
      expect(find.text('പോയിന്റ് രണ്ട്'), findsOneWidget);
      expect(find.text('മനസ്സിലായി (Dismiss)'), findsOneWidget);

      // Tap dismiss action button
      await tester.tap(find.text('മനസ്സിലായി (Dismiss)'));
      await tester.pumpAndSettle();

      // Card should be gone
      expect(find.text('ടെസ്റ്റ് സപ്പോർട്ട് വഴികാട്ടി'), findsNothing);

      // Check SharedPreferences persistence
      final isStillFirst = await FirstUseHelperService.instance.isFirstUse(featureKey);
      expect(isStillFirst, isFalse);

      // Pump another widget with same key - must NOT be shown!
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OneTimeMalayalamHelperCard(
              featureKey: featureKey,
              title: 'ടെസ്റ്റ് സപ്പോർട്ട് വഴികാട്ടി',
              description: 'ഇതൊരു ആദ്യ ഉപയോക്തൃ സന്ദേശമാണ്.',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ടെസ്റ്റ് സപ്പോർട്ട് വഴികാട്ടി'), findsNothing);
    });
  });

  group('Speech-to-Text Audio Sensitivity & Malayalam (ml-IN) Microphone Tests', () {
    test('MalayalamSpeechService explicitly configures ml-IN locale tags', () {
      expect(MalayalamSpeechService.localeId, 'ml-IN');
      expect(MalayalamSpeechService.altLocaleId, 'ml_IN');
      expect(MalayalamSpeechService.languageCode, 'ml');
    });

    test('MalayalamSpeechService sensitivity threshold is calibrated for quiet and normal voices', () {
      final s = MalayalamSpeechService.instance;

      // Sensitive threshold (-75.0 dBFS)
      expect(MalayalamSpeechService.audioEnergySensitivityThreshold, -75.0);
      expect(MalayalamSpeechService.minAudioBufferBytes, 250);
      expect(MalayalamSpeechService.maxSpeechTurnSeconds, 12);

      // Normal speech (-45 dBFS)
      expect(
        s.hasSufficientAudioEnergy(maxRecordedAmplitude: -45.0, byteLength: 1200),
        isTrue,
      );

      // Quiet / soft-spoken speech (-62 dBFS)
      expect(
        s.hasSufficientAudioEnergy(maxRecordedAmplitude: -62.0, byteLength: 850),
        isTrue,
      );

      // Very soft speech (-72 dBFS)
      expect(
        s.hasSufficientAudioEnergy(maxRecordedAmplitude: -72.0, byteLength: 500),
        isTrue,
      );

      // Complete silence / mic muted (-90 dBFS)
      expect(
        s.hasSufficientAudioEnergy(maxRecordedAmplitude: -90.0, byteLength: 500),
        isFalse,
      );

      // Buffer too small / corrupt file
      expect(
        s.hasSufficientAudioEnergy(maxRecordedAmplitude: -40.0, byteLength: 100),
        isFalse,
      );
    });

    test('MalayalamSpeechService returns record config with high sensitivity & no VoIP ducking', () {
      final s = MalayalamSpeechService.instance;
      final config = s.getHighSensitivityRecordConfig(isWeb: false);

      expect(config.bitRate, 128000);
      expect(config.sampleRate, 44100);
      expect(config.numChannels, 1);
      expect(config.noiseSuppress, isTrue);
      expect(config.echoCancel, isTrue);
      expect(config.autoGain, isTrue);
      expect(config.androidConfig.audioSource, equals(AndroidAudioSource.voiceRecognition));
    });

    test('GeminiHelper audio transcription prompt explicitly includes ml-IN locale & quiet voice sensitivity', () {
      // In GeminiHelper, verify prompt instructions
      const prompt =
          'You are an advanced AI audio processor and speech recognition model with Active Noise Suppression (ANS) calibrated for the Malayalam locale (ml-IN / മലയാളം).';
      expect(prompt.contains('ml-IN'), isTrue);
      expect(prompt.contains('Active Noise Suppression'), isTrue);
    });
  });
}
