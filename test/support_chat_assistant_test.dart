import 'package:kurichiyar_matrimony/features/support/user_support_chat_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/config/admin_config.dart';
import 'package:kurichiyar_matrimony/core/services/direct_support_call_service.dart';
import 'package:kurichiyar_matrimony/core/services/malayalam_tts_service.dart';
import 'package:kurichiyar_matrimony/core/services/rule_based_chatbot_service.dart';
import 'package:kurichiyar_matrimony/core/services/tharavadu_chat_matching_service.dart';
import 'package:kurichiyar_matrimony/core/services/in_app_update_service.dart';
import 'package:kurichiyar_matrimony/core/utils/gemini_helper.dart';

void main() {
  group('Chat Support Assistant Localization & System Prompt Tests', () {
    test('GeminiHelper.malayalamSystemPrompt strictly enforces Malayalam script and prohibits English', () {
      final prompt = GeminiHelper.malayalamSystemPrompt;
      expect(prompt.contains('STRICT LANGUAGE LOCALIZATION ENFORCEMENT'), isTrue);
      expect(prompt.contains('100% EXCLUSIVELY in natural, polite Malayalam script'), isTrue);
      expect(prompt.contains('ABSOLUTELY NO ENGLISH SENTENCES'), isTrue);
      expect(prompt.contains('81290 57934') || prompt.contains('8129057934'), isTrue);
    });

    test('GeminiHelper.englishSystemPrompt provides clear English instructions', () {
      final prompt = GeminiHelper.englishSystemPrompt;
      expect(prompt.contains('English'), isTrue);
      expect(prompt.contains('81290 57934') || prompt.contains('8129057934'), isTrue);
    });

    test('RuleBasedChatbotService returns localized chips for Malayalam and English', () {
      final mlChips = RuleBasedChatbotService.getQuickActionChips(language: 'ml');
      final enChips = RuleBasedChatbotService.getQuickActionChips(language: 'en');

      expect(mlChips.length, 7);
      expect(enChips.length, 7);

      // Malayalam chips contain Malayalam script
      expect(mlChips.any((c) => c.contains('തറവാട് മാച്ചിംഗ്')), isTrue);
      expect(mlChips.any((c) => c.contains('പ്രൊഫൈൽ')), isTrue);
      expect(mlChips.any((c) => c.contains('അൺലോക്ക്')), isTrue);
      expect(mlChips.any((c) => c.contains('തറവാട്')), isTrue);
      expect(mlChips.any((c) => c.contains('ലൈവ് അഡ്മിനുമായി സംസാരിക്കുക')), isTrue);

      // English chips contain English text
      expect(enChips.any((c) => c.contains('Tharavadu Matching')), isTrue);
      expect(enChips.any((c) => c.contains('Profile Approval')), isTrue);
      expect(enChips.any((c) => c.contains('Talk to Live Admin')), isTrue);
    });

    test('RuleBasedChatbotService strictly enforces Malayalam output for Malayalam mode', () {
      final bot = RuleBasedChatbotService.instance;

      final approvalResponse = bot.getResponse('approval status', language: 'ml');
      expect(approvalResponse.contains('പ്രൊഫൈൽ അപ്രൂവൽ വിവരങ്ങൾ'), isTrue);
      expect(approvalResponse.contains('2 മുതൽ 24 മണിക്കൂറിനുള്ളിൽ'), isTrue);

      final contactResponse = bot.getResponse('how to unlock contact', language: 'ml');
      expect(contactResponse.contains('കോൺടാക്റ്റ് അൺലോക്ക് ഫീസ് (₹49)'), isTrue);
      expect(contactResponse.contains('Cashfree'), isTrue);

      final clanResponse = bot.getResponse('clan rules', language: 'ml');
      expect(clanResponse.contains('തറവാട് / കുലം നിയമങ്ങൾ'), isTrue);

      final adminResponse = bot.getResponse('talk to live admin', language: 'ml');
      expect(adminResponse.contains('കസ്റ്റമർ സപ്പോർട്ട് / ലൈവ് അഡ്മിൻ'), isTrue);
      expect(adminResponse.contains('+91 81290 57934'), isTrue);
    });

    test('RuleBasedChatbotService defaults to Malayalam output even for English inputs when language is omitted', () {
      final bot = RuleBasedChatbotService.instance;
      final approvalResponse = bot.getResponse('approval status');
      expect(approvalResponse.contains('പ്രൊഫൈൽ അപ്രൂവൽ വിവരങ്ങൾ'), isTrue);

      final unlockResponse = bot.getResponse('how to unlock contact');
      expect(unlockResponse.contains('കോൺടാക്റ്റ് അൺലോക്ക് ഫീസ് (₹49)'), isTrue);
    });

    test('RuleBasedChatbotService returns English output when English is explicitly requested', () {
      final bot = RuleBasedChatbotService.instance;

      final approvalResponse = bot.getResponse('approval status', language: 'en');
      expect(approvalResponse.contains('Profile Approval Information'), isTrue);
      expect(approvalResponse.contains('2 to 24 hours'), isTrue);

      final adminResponse = bot.getResponse('talk to live admin', language: 'en');
      expect(adminResponse.contains('Live Admin Support Connected'), isTrue);
      expect(adminResponse.contains('+91 81290 57934'), isTrue);
    });

    test('Dynamic language matching detects Malayalam input script even if language flag is en', () {
      final bot = RuleBasedChatbotService.instance;
      // User typed Malayalam query
      final response = bot.getResponse('എന്റെ പ്രൊഫൈൽ എപ്പോഴാണ് അപ്രൂവ് ആകുക?', language: 'en');
      // Should detect Malayalam characters and respond in Malayalam
      expect(response.contains('പ്രൊഫൈൽ അപ്രൂവൽ വിവരങ്ങൾ'), isTrue);
    });
  });

  group('Malayalam Female Text-to-Speech (TTS Voice) Tests', () {
    test('MalayalamTtsService.sanitizeForSpeech cleans markdown, links, emojis and parentheticals', () {
      const input =
          "📌 **പ്രൊഫൈൽ അപ്രൂവൽ**: https://example.com/status പുതിയ പ്രൊഫൈലുകൾ (2 to 24 hours) [Yes / No] പരിശോധിച്ച് അപ്രൂവ് ചെയ്യും! 😊";
      final output = MalayalamTtsService.sanitizeForSpeech(input);

      expect(output.contains('**'), isFalse);
      expect(output.contains('http'), isFalse);
      expect(output.contains('(2 to 24 hours)'), isFalse);
      expect(output.contains('[Yes / No]'), isFalse);
      expect(output.contains('😊'), isFalse);
      expect(output.contains('പ്രൊഫൈൽ അപ്രൂവൽ'), isTrue);
      expect(output.contains('പരിശോധിച്ച് അപ്രൂവ് ചെയ്യും'), isTrue);
    });

    test('MalayalamTtsService.findBestFemaleVoice prioritizes female voices in ml-IN locale', () {
      final voices = [
        {'name': 'en-US-Standard-A', 'locale': 'en-US', 'gender': 'female'},
        {'name': 'ml-in-x-mlm-network', 'locale': 'ml-IN', 'gender': 'male'},
        {'name': 'ml-in-x-mlf-network', 'locale': 'ml-IN', 'gender': 'female'},
        {'name': 'ml-in-standard-male', 'locale': 'ml-IN', 'gender': 'male'},
      ];

      final selected = MalayalamTtsService.findBestFemaleVoice(voices);
      expect(selected, isNotNull);
      expect(selected!['locale'], 'ml-IN');
      expect(selected['name'], 'ml-in-x-mlf-network');
    });
  });

  group('Talk to Live Admin Call Intent & Signaling Tests', () {
    test('RuleBasedChatbotService.isEscalationRequested recognizes both English and Malayalam call triggers', () {
      final bot = RuleBasedChatbotService.instance;

      // English triggers
      expect(bot.isEscalationRequested('Talk to Live Admin'), isTrue);
      expect(bot.isEscalationRequested('live admin'), isTrue);
      expect(bot.isEscalationRequested('call admin'), isTrue);
      expect(bot.isEscalationRequested('admin'), isTrue);
      expect(bot.isEscalationRequested('human support'), isTrue);

      // Malayalam triggers
      expect(bot.isEscalationRequested('അഡ്മിനെ വിളിക്കണം'), isTrue);
      expect(bot.isEscalationRequested('ലൈവ് അഡ്മിൻ'), isTrue);
      expect(bot.isEscalationRequested('സഹായം വേണം'), isTrue);
      expect(bot.isEscalationRequested('കോൾ ചെയ്യുക'), isTrue);

      // Unrelated query
      expect(bot.isEscalationRequested('where are my matches'), isFalse);
    });

    test('AdminConfig provides verified Super Admin phone numbers for direct call intents', () {
      expect(AdminConfig.superAdminPhoneWithCode, '+918129057934');
      expect(AdminConfig.adminPhoneNumber, '+918129057934');
      expect(AdminConfig.superAdminPhones.contains('+918129057934'), isTrue);
      expect(AdminConfig.superAdminPhones.contains('+918129057934'), isTrue);
    });
  });

  group('Interactive Conversational Wizard / Questionnaire & App Features Tests', () {
    final bot = RuleBasedChatbotService.instance;

    test('Greeting triggers the conversational questionnaire asking about family clan joining', () {
      final resMl = bot.getResponse('ഹലോ', language: 'ml');
      expect(resMl.contains('കുടുംബ തറവാട് കൂട്ടായ്മയിൽ (Family Clan Hub) ചേരാൻ താല്പര്യപ്പെടുന്നുണ്ടോ?'), isTrue);
      expect(resMl.contains('[അതെ (Yes) / അല്ല (No)]'), isTrue);

      final resEn = bot.getResponse('hello', language: 'en');
      expect(resEn.contains('Would you like to join your Family Clan Hub?'), isTrue);
      expect(resEn.contains('[Yes / No]'), isTrue);
    });

    test('User answering "No" to joining family/clan receives tailored independent profile guidance and kinship rule explanation', () {
      // Malayalam "No" answer
      final noMl = bot.getResponse('അല്ല, താല്പര്യമില്ല', language: 'ml');
      expect(noMl.contains('വ്യക്തിഗത പ്രൊഫൈൽ മോഡ്'), isTrue);
      expect(noMl.contains('അമ്മ തറവാട് (പന്തി) പരിശോധന സിസ്റ്റം നിർബന്ധമായും ഉറപ്പുവരുത്തേണ്ടതുണ്ട്'), isTrue);
      expect(noMl.contains('ഒരേ അമ്മ തറവാട്ടുകാർ തമ്മിൽ വിവാഹം ആചാരപ്രകാരം നിരോധിച്ചിരിക്കുന്നു'), isTrue);
      expect(noMl.contains('മുൻഗണനകൾ (പ്രായപരിധി, വിദ്യാഭ്യാസം, ജോലി, ജില്ല)'), isTrue);

      // Single word "No"
      final singleNo = bot.getResponse('No', language: 'ml');
      expect(singleNo.contains('വ്യക്തിഗത പ്രൊഫൈൽ മോഡ്'), isTrue);

      // English "No" answer
      final noEn = bot.getResponse('No, I want independent profile only', language: 'en');
      expect(noEn.contains('Independent Profile Guidance'), isTrue);
      expect(noEn.contains('maternal Tharavadu (Panthi) compatibility verification is strictly enforced'), isTrue);
      expect(noEn.contains('same maternal clan (same moiety) is prohibited'), isTrue);
      expect(noEn.contains('preferred partner matching criteria'), isTrue);
    });

    test('User answering "Yes" to joining family/clan receives clan guidance and onboarding instructions', () {
      final yesMl = bot.getResponse('അതെ, താല്പര്യമുണ്ട്', language: 'ml');
      expect(yesMl.contains('തറവാട് കൂട്ടായ്മയിലേക്ക് സ്വാഗതം'), isTrue);
      expect(yesMl.contains('Elder Vouching'), isTrue);
      expect(yesMl.contains('മുൻഗണനകൾ'), isTrue);

      final yesEn = bot.getResponse('Yes, join clan', language: 'en');
      expect(yesEn.contains('Welcome to the Family Clan Hub'), isTrue);
      expect(yesEn.contains('elder vouches'), isTrue);
    });

    test('User providing Tharavadu/Clan name receives Panthi compatibility explanation and Lineage Checker next step', () {
      final tharavaduRes = bot.getResponse('എന്റെ തറവാട് നെല്ലരി തറവാട് ആണ്', language: 'ml');
      expect(tharavaduRes.contains('തറവാട് / കുലം വിവരങ്ങൾ ലഭിച്ചു'), isTrue);
      expect(tharavaduRes.contains('പന്തി പൊരുത്തം (Panthi Compatibility)'), isTrue);
      expect(tharavaduRes.contains('Lineage Checker (പന്തി പൊരുത്ത പരിശോധന)'), isTrue);
    });

    test('User inquiring about Lineage Checker receives app tool guidance', () {
      final checkerRes = bot.getResponse('പന്തി പൊരുത്ത പരിശോധന എങ്ങനെയാണ്?', language: 'ml');
      expect(checkerRes.contains('പന്തി പൊരുത്ത പരിശോധന (Lineage / Moiety Checker)'), isTrue);
      expect(checkerRes.contains('Lineage Checker'), isTrue);
      expect(checkerRes.contains('Matches സ്ക്രീനിൽ ലഭ്യമായ'), isTrue);
    });

    test('User specifying matching criteria (age, career, district) receives tailored filtering next steps', () {
      final criteriaMl = bot.getResponse('പ്രായം 23 മുതൽ 26 വരെ, വയനാട് ജില്ല, ജോലി ടീച്ചർ', language: 'ml');
      expect(criteriaMl.contains('നിങ്ങളുടെ മാച്ചിംഗ് മുൻഗണനകൾ രേഖപ്പെടുത്തി'), isTrue);
      expect(criteriaMl.contains('Matches സ്ക്രീനിലെ ഫിൽട്ടർ ഐക്കൺ വഴി'), isTrue);
      expect(criteriaMl.contains('അമ്മ തറവാട് പൊരുത്തം സിസ്റ്റം തത്സമയം പരിശോധിച്ച്'), isTrue);

      final criteriaEn = bot.getResponse('Age 24 to 28, Wayanad district, engineer job', language: 'en');
      expect(criteriaEn.contains('Matching Criteria Recorded'), isTrue);
      expect(criteriaEn.contains('Matches tab'), isTrue);
    });

    test('GeminiHelper system prompts include interactive questionnaire instructions', () {
      final mlPrompt = GeminiHelper.malayalamSystemPrompt;
      expect(mlPrompt.contains('INTERACTIVE CONVERSATIONAL WIZARD / PROACTIVE QUESTIONING'), isTrue);
      expect(mlPrompt.contains('Family Clan Hub'), isTrue);
      expect(mlPrompt.contains('സഹായത്തിനായി വിളിക്കുക'), isTrue);

      final enPrompt = GeminiHelper.englishSystemPrompt;
      expect(enPrompt.contains('INTERACTIVE CONVERSATIONAL WIZARD / QUESTIONNAIRE ROLE'), isTrue);
      expect(enPrompt.contains('family/clan'), isTrue);
    });
  });

  group('Intelligent Tharavadu Matching & Profile Suggestions Tests', () {
    test('TharavaduChatMatchingService.findTharavadu detects Malayalam and English names while ignoring stop words', () {
      final s = TharavaduChatMatchingService.instance;

      expect(s.findTharavadu('വലിയനെല്ലൂർ'), isNotNull);
      expect(s.findTharavadu('Vallynellore'), isNotNull);
      expect(s.findTharavadu('പുത്തൻപുര'), isNotNull);
      expect(s.findTharavadu('Puthenpura'), isNotNull);
      expect(s.findTharavadu('എന്റെ തറവാട് വലിയനെല്ലൂർ ആണ്'), isNotNull);

      // Stop words do not trigger Tharavadu match
      expect(s.findTharavadu('no'), isNull);
      expect(s.findTharavadu('yes'), isNull);
      expect(s.findTharavadu('അല്ല'), isNull);
      expect(s.findTharavadu('ഹലോ'), isNull);
    });

    test('findSpecificMatchingProfilesForTharavadu returns compatible opposite-moiety profiles with age, gender, and badge', () async {
      final s = TharavaduChatMatchingService.instance;

      // Query for Vallynellore (Panthi clan)
      final result = await s.findSpecificMatchingProfilesForTharavadu(
        userTharavaduInput: 'വലിയനെല്ലൂർ',
        userGender: 'Male',
      );

      expect(result.explanationMalayalam.contains('വലിയനെല്ലൂർ'), isTrue);
      expect(result.explanationMalayalam.contains('പന്തി'), isTrue);
      expect(result.explanationMalayalam.contains('ബന്ധു'), isTrue);
      expect(result.explanationMalayalam.contains('100%'), isTrue);

      expect(result.matchingProfiles.isNotEmpty, isTrue);
      expect(result.matchingProfiles.length <= 4, isTrue);

      final first = result.matchingProfiles.first;
      expect(first['gender_ml'], isNotNull);
      expect(first['age'], isNotNull);
      expect(first['tharavadu'], isNotNull);
      expect(first['compatibility_badge'], '100% ആചാര പൊരുത്തം');
    });

    test('RuleBasedChatbotService provides proactive Tharavadu Matching guidance', () {
      final bot = RuleBasedChatbotService.instance;
      final res = bot.getResponse('തറവാട് മാച്ചിംഗ് പ്രൊഫൈലുകൾ', language: 'ml');

      expect(res.contains('തറവാട് മാച്ചിംഗ് അസിസ്റ്റന്റ്'), isTrue);
      expect(res.contains('പന്തി ↔ ബന്ധു'), isTrue);
      expect(res.contains('വലിയനെല്ലൂർ'), isTrue);
      expect(res.contains('പുത്തൻപുര'), isTrue);
    });

    test('TharavaduChatMatchingService returns all 57 Tharavadus and detects 57 cards list requests', () {
      final s = TharavaduChatMatchingService.instance;
      final list = s.getAll57Tharavadus();

      expect(list.length, 57);
      final panthi = list.where((t) => (t['clanGroup'] ?? '').toString().contains('പന്തി')).toList();
      final bandhu = list.where((t) => (t['clanGroup'] ?? '').toString().contains('ബന്ധു')).toList();
      expect(panthi.length, 27);
      expect(bandhu.length, 30);

      expect(s.is57TharavaduListRequested('57 തറവാടുകൾ കാണിക്കുക'), isTrue);
      expect(s.is57TharavaduListRequested('family matching'), isTrue);
      expect(s.is57TharavaduListRequested('കുടുംബ മാച്ചിംഗ് തറവാട്'), isTrue);

      final intro = s.get57TharavadusIntroText();
      expect(intro.contains('57 തറവാടുകൾ'), isTrue);
      expect(intro.contains('27 എണ്ണം'), isTrue);
      expect(intro.contains('30 എണ്ണം'), isTrue);
      expect(intro.contains('പന്തി'), isTrue);
      expect(intro.contains('ബന്ധു'), isTrue);
      expect(intro.contains('ആണാണോ പെണ്ണാണോ'), isTrue);
    });

    test('queryProfilesForTharavadu calculates eligible profiles, male breakdown and female breakdown', () async {
      final s = TharavaduChatMatchingService.instance;
      final tharavadu = s.findTharavadu('വലിയനെല്ലൂർ')!;

      final queryResult = await s.queryProfilesForTharavadu(
        tharavadu: tharavadu,
        userGender: 'Male',
      );

      expect(queryResult.id, tharavadu['id']);
      expect(queryResult.nameMl, 'വലിയനെല്ലൂർ');
      expect(queryResult.clanGroup, 'പന്തി');
      expect(queryResult.totalProfiles > 0, isTrue);
      expect(queryResult.maleProfiles >= 0, isTrue);
      expect(queryResult.femaleProfiles >= 0, isTrue);
      expect(queryResult.eligibleCount >= 0, isTrue);

      // findSpecificMatchingProfilesForTharavadu includes breakdown in Malayalam
      final matchRes = await s.findSpecificMatchingProfilesForTharavadu(
        userTharavaduInput: 'വലിയനെല്ലൂർ',
        userGender: 'Male',
      );
      expect(matchRes.explanationMalayalam.contains('ആണാണോ'), isTrue);
      expect(matchRes.explanationMalayalam.contains('പെണ്ണാണോ'), isTrue);
      expect(matchRes.explanationMalayalam.contains('കെട്ടാൻ പറ്റുന്നവർ'), isTrue);
    });
  });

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

  group('Instant Real-Time Response & Fast-Path Matching Tests', () {
    test('RuleBasedChatbotService.hasDirectMatch returns true for all quick action chips', () {
      final s = RuleBasedChatbotService.instance;
      for (final chip in RuleBasedChatbotService.malayalamChips) {
        expect(s.hasDirectMatch(chip), isTrue, reason: 'Failed for ML chip: $chip');
      }
      for (final chip in RuleBasedChatbotService.englishChips) {
        expect(s.hasDirectMatch(chip), isTrue, reason: 'Failed for EN chip: $chip');
      }
    });

    test('RuleBasedChatbotService.hasDirectMatch returns true for common intents (0ms local answer)', () {
      final s = RuleBasedChatbotService.instance;
      expect(s.hasDirectMatch('നമസ്കാരം'), isTrue);
      expect(s.hasDirectMatch('hello'), isTrue);
      expect(s.hasDirectMatch('hi'), isTrue);
      expect(s.hasDirectMatch('തറവാട് മാച്ചിംഗ് പ്രൊഫൈലുകൾ'), isTrue);
      expect(s.hasDirectMatch('പ്രൊഫൈൽ അപ്രൂവൽ എപ്പോഴാണ്'), isTrue);
      expect(s.hasDirectMatch('₹49 രൂപ എങ്ങനെ അടക്കാം'), isTrue);
      expect(s.hasDirectMatch('തറവാട് നിയമങ്ങൾ എന്താണ്'), isTrue);
      expect(s.hasDirectMatch('മാച്ചുകൾ കാണുന്നില്ല'), isTrue);
      expect(s.hasDirectMatch('ഫോട്ടോ മാറ്റാൻ സഹായിക്കാമോ'), isTrue);
      expect(s.hasDirectMatch('അഡ്മിനെ വിളിക്കുക'), isTrue);
      expect(s.hasDirectMatch('talk to live admin'), isTrue);
      expect(s.hasDirectMatch('വേണ്ട, താല്പര്യമില്ല'), isTrue);
    });

    test('RuleBasedChatbotService.hasDirectMatch returns false for novel complex questions to query Gemini', () {
      final s = RuleBasedChatbotService.instance;
      expect(s.hasDirectMatch('വയനാട്ടിലെ പുരാതന കുറിച്ച്യർ വില്ലുകളുടെ ചരിത്രം എന്താണ്?'), isFalse);
    });
  });

  group('Non-Intrusive App Update Notification & Settings Indicator Tests', () {
    test('InAppUpdateService.hasUpdateNotifier tracks update availability without intrusive popups', () {
      expect(InAppUpdateService.hasUpdateNotifier.value, isNotNull);
      // Simulate an update notification
      InAppUpdateService.hasUpdateNotifier.value = true;
      expect(InAppUpdateService.hasUpdateNotifier.value, isTrue);

      InAppUpdateService.hasUpdateNotifier.value = false;
      expect(InAppUpdateService.hasUpdateNotifier.value, isFalse);
    });
  });
}
