import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/localization/app_lang.dart';
import 'package:kurichiyar_matrimony/core/localization/app_strings.dart';
import 'package:kurichiyar_matrimony/core/localization/checker_strings_en.dart';
import 'package:kurichiyar_matrimony/core/localization/checker_strings_hi.dart';
import 'package:kurichiyar_matrimony/core/localization/checker_strings_ml.dart';
import 'package:kurichiyar_matrimony/core/localization/extra_strings_en.dart';
import 'package:kurichiyar_matrimony/core/localization/extra_strings_hi.dart';
import 'package:kurichiyar_matrimony/core/localization/extra_strings_ml.dart';
import 'package:kurichiyar_matrimony/core/localization/family_tree_strings_en.dart';
import 'package:kurichiyar_matrimony/core/localization/family_tree_strings_hi.dart';
import 'package:kurichiyar_matrimony/core/localization/family_tree_strings_ml.dart';
import 'package:kurichiyar_matrimony/core/localization/guest_auth_strings_en.dart';
import 'package:kurichiyar_matrimony/core/localization/guest_auth_strings_hi.dart';
import 'package:kurichiyar_matrimony/core/localization/guest_auth_strings_ml.dart';
import 'package:kurichiyar_matrimony/core/localization/landing_notes_strings_en.dart';
import 'package:kurichiyar_matrimony/core/localization/landing_notes_strings_hi.dart';
import 'package:kurichiyar_matrimony/core/localization/landing_notes_strings_ml.dart';
import 'package:kurichiyar_matrimony/core/localization/profile_strings_en.dart';
import 'package:kurichiyar_matrimony/core/localization/profile_strings_hi.dart';
import 'package:kurichiyar_matrimony/core/localization/profile_strings_ml.dart';
import 'package:kurichiyar_matrimony/core/localization/script_purity.dart';
import 'package:kurichiyar_matrimony/core/localization/settings_strings_en.dart';
import 'package:kurichiyar_matrimony/core/localization/settings_strings_hi.dart';
import 'package:kurichiyar_matrimony/core/localization/settings_strings_ml.dart';
import 'package:kurichiyar_matrimony/core/localization/strings_en.dart';
import 'package:kurichiyar_matrimony/core/localization/strings_hi.dart';
import 'package:kurichiyar_matrimony/core/localization/strings_ml.dart';
import 'package:kurichiyar_matrimony/core/utils/legal_strings.dart';

void main() {
  test('all AppStrings tables satisfy strict zero-mix purity', () {
    final checks = <AppLang, Map<String, String>>{
      AppLang.en: {
        ...appStringsEn, ...appExtraStringsEn, ...appProfileStringsEn,
        ...appCheckerStringsEn, ...appFamilyTreeStringsEn,
        ...appGuestAuthStringsEn, ...appSettingsStringsEn, ...appLandingNotesStringsEn,
      },
      AppLang.ml: {
        ...appStringsMl, ...appExtraStringsMl, ...appProfileStringsMl,
        ...appCheckerStringsMl, ...appFamilyTreeStringsMl,
        ...appGuestAuthStringsMl, ...appSettingsStringsMl, ...appLandingNotesStringsMl,
      },
      AppLang.hi: {
        ...appStringsHi, ...appExtraStringsHi, ...appProfileStringsHi,
        ...appCheckerStringsHi, ...appFamilyTreeStringsHi,
        ...appGuestAuthStringsHi, ...appSettingsStringsHi, ...appLandingNotesStringsHi,
      },
    };
    for (final entry in checks.entries) {
      for (final kv in entry.value.entries) {
        final cleaned = kv.value.replaceAll(RegExp(r'\{[^}]+\}'), '');
        expect(isScriptPure(cleaned, entry.key), isTrue,
            reason: '${entry.key.name}.${kv.key} is impure: ${kv.value}');
      }
    }
  });

  test('all legal policy sections satisfy strict zero-mix purity', () {
    for (final lang in AppLang.values) {
      for (final doc in ['terms', 'privacy', 'refund']) {
        for (final s in legalLocalSections(lang, doc)) {
          expect(isScriptPure(s.heading, lang), isTrue, reason: '$lang $doc heading: ${s.heading}');
          expect(isScriptPure(s.body, lang), isTrue, reason: '$lang $doc body: ${s.body}');
        }
      }
    }
  });

  test('guest, login, registration, and shell contract strings match exactly', () {
    expect(AppStrings.byLang(AppLang.en, 'register'), 'Register');
    expect(AppStrings.byLang(AppLang.en, 'signIn'), 'Sign In');
    expect(AppStrings.byLang(AppLang.en, 'searchProfilesHint'), 'Search profiles...');
    expect(AppStrings.byLang(AppLang.en, 'allContent'), 'All Content');
    expect(AppStrings.byLang(AppLang.en, 'profilesFilter'), 'Profiles');
    expect(AppStrings.byLang(AppLang.en, 'moietyCompatChecker'), 'Moiety Compatibility Checker');
    expect(AppStrings.byLang(AppLang.en, 'registerOrLogin'), 'Register / Login');

    expect(AppStrings.byLang(AppLang.ml, 'register'), 'രജിസ്റ്റർ');
    expect(AppStrings.byLang(AppLang.ml, 'signIn'), 'ലോഗിൻ');
    expect(AppStrings.byLang(AppLang.ml, 'searchProfilesHint'), 'പ്രൊഫൈലുകൾ തിരയുക...');
    expect(AppStrings.byLang(AppLang.ml, 'allContent'), 'എല്ലാ വിവരങ്ങളും');
    expect(AppStrings.byLang(AppLang.ml, 'profilesFilter'), 'പ്രൊഫൈലുകൾ');
    expect(AppStrings.byLang(AppLang.ml, 'moietyCompatChecker'), 'ഗോത്ര പൊരുത്ത പരിശോധന');
    expect(AppStrings.byLang(AppLang.ml, 'registerOrLogin'), 'രജിസ്റ്റർ / ലോഗിൻ');

    expect(AppStrings.byLang(AppLang.hi, 'register'), 'पंजीकरण');
    expect(AppStrings.byLang(AppLang.hi, 'signIn'), 'लॉगिन');
    expect(AppStrings.byLang(AppLang.hi, 'searchProfilesHint'), 'प्रोफ़ाइल खोजें...');
    expect(AppStrings.byLang(AppLang.hi, 'allContent'), 'सभी विवरण');
    expect(AppStrings.byLang(AppLang.hi, 'profilesFilter'), 'प्रोफ़ाइल');
    expect(AppStrings.byLang(AppLang.hi, 'moietyCompatChecker'), 'गोत्र मिलान जांच');
    expect(AppStrings.byLang(AppLang.hi, 'registerOrLogin'), 'पंजीकरण / लॉगिन');

    expect(AppStrings.byLang(AppLang.en, 'groomClan'), "Groom's Clan");
    expect(AppStrings.byLang(AppLang.en, 'brideClan'), "Bride's Clan");
    expect(AppStrings.byLang(AppLang.en, 'checkCompatibility'), 'Check Compatibility');
    expect(AppStrings.byLang(AppLang.ml, 'groomClan'), 'വരന്റെ ഗോത്രം');
    expect(AppStrings.byLang(AppLang.ml, 'brideClan'), 'വധുവിന്റെ ഗോത്രം');
    expect(AppStrings.byLang(AppLang.ml, 'checkCompatibility'), 'പൊരുത്തം പരിശോധിക്കുക');
    expect(AppStrings.byLang(AppLang.hi, 'groomClan'), 'वर का गोत्र');
    expect(AppStrings.byLang(AppLang.hi, 'brideClan'), 'वधू का गोत्र');
    expect(AppStrings.byLang(AppLang.hi, 'checkCompatibility'), 'अनुकूलता जांचें');

    expect(AppStrings.byLang(AppLang.en, 'languageLabel'), 'Language');
    expect(AppStrings.byLang(AppLang.en, 'languageNativeName'), 'English');
    expect(AppStrings.byLang(AppLang.ml, 'languageLabel'), 'ഭാഷ');
    expect(AppStrings.byLang(AppLang.ml, 'languageNativeName'), 'മലയാളം');
    expect(AppStrings.byLang(AppLang.hi, 'languageLabel'), 'भाषा');
    expect(AppStrings.byLang(AppLang.hi, 'languageNativeName'), 'हिन्दी');

    expect(AppStrings.byLang(AppLang.ml, 'ageYears', args: {'age': '33'}), '33 വയസ്സ്');
    expect(AppStrings.byLang(AppLang.ml, 'likeAction'), 'താല്പര്യം');
    expect(AppStrings.byLang(AppLang.ml, 'infoLabel'), 'വിവരങ്ങൾ');
    expect(AppStrings.byLang(AppLang.ml, 'anyValue'), 'ഏതും');
    expect(AppStrings.byLang(AppLang.ml, 'poweredByBranding'), 'മധുവും റിനീഷും ഒരുക്കിയത്');
    expect(AppStrings.byLang(AppLang.en, 'poweredByBranding'), 'Powered by Madhu & Rineesh');
    expect(AppStrings.byLang(AppLang.hi, 'poweredByBranding'), 'मधु और रिनीश द्वारा निर्मित');

    expect(AppStrings.byLang(AppLang.en, 'ageShort', args: {'age': '33'}), '33 yrs');
    expect(AppStrings.byLang(AppLang.ml, 'ageShort', args: {'age': '33'}), '33 വയസ്സ്');
    expect(AppStrings.byLang(AppLang.hi, 'ageShort', args: {'age': '33'}), '33 वर्ष');
    expect(AppStrings.byLang(AppLang.en, 'communityNotesTitle'), 'Community Notes');
    expect(AppStrings.byLang(AppLang.en, 'communityNotesFallback'), 'Verified profiles, family heritage, and important updates.');
    expect(AppStrings.byLang(AppLang.ml, 'communityNotesTitle'), 'സമുദായ കുറിപ്പുകൾ');
    expect(AppStrings.byLang(AppLang.ml, 'communityNotesFallback'), 'സ്ഥിരീകരിച്ച പ്രൊഫൈലുകൾ, കുടുംബ പാരമ്പര്യം, പ്രധാന അറിയിപ്പുകൾ.');
    expect(AppStrings.byLang(AppLang.hi, 'communityNotesTitle'), 'समुदाय नोट्स');
    expect(AppStrings.byLang(AppLang.hi, 'communityNotesFallback'), 'सत्यापित प्रोफ़ाइल, पारिवारिक विरासत और महत्वपूर्ण सूचनाएं।');
  });

  test('enforceScriptPurity fails closed and preserves technical tokens', () {
    expect(enforceScriptPurity('പൊരുത്തം (Moiety Checker)', AppLang.ml), 'പൊരുത്തം');
    expect(enforceScriptPurity('Moiety Checker (പൊരുത്തം)', AppLang.en), 'Moiety Checker');
    expect(enforceScriptPurity('गोत्र मिलान (Moiety)', AppLang.hi), 'गोत्र मिलान');
    expect(enforceScriptPurity('Only English', AppLang.ml), defaultPureFallback(AppLang.ml));
    expect(enforceScriptPurity('Only English', AppLang.hi), defaultPureFallback(AppLang.hi));
    expect(AppStrings.byLang(AppLang.ml, 'missing_key'), 'ലഭ്യമല്ല');
    expect(AppStrings.byLang(AppLang.hi, 'missing_key'), 'अनुपलब्ध');
    final withEmail = enforceScriptPurity('ബന്ധപ്പെടുക help@example.com ₹500', AppLang.ml);
    expect(withEmail, contains('help@example.com'));
    expect(withEmail, contains('₹500'));
  });
}
