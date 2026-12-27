import 'package:flutter/widgets.dart';
import 'app_lang.dart';
import 'checker_strings_en.dart';
import 'checker_strings_hi.dart';
import 'checker_strings_ml.dart';
import 'community_strings_en.dart';
import 'community_strings_hi.dart';
import 'community_strings_ml.dart';
import 'community_flow_strings_en.dart';
import 'community_flow_strings_hi.dart';
import 'community_flow_strings_ml.dart';
import 'extra_strings_en.dart';
import 'extra_strings_hi.dart';
import 'extra_strings_ml.dart';
import 'family_tree_strings_en.dart';
import 'family_tree_strings_hi.dart';
import 'family_tree_strings_ml.dart';
import 'guest_auth_strings_en.dart';
import 'guest_auth_strings_hi.dart';
import 'guest_auth_strings_ml.dart';
import 'landing_notes_strings_en.dart';
import 'landing_notes_strings_hi.dart';
import 'landing_notes_strings_ml.dart';
import 'notification_strings_en.dart';
import 'notification_strings_hi.dart';
import 'notification_strings_ml.dart';
import 'profile_strings_en.dart';
import 'profile_strings_hi.dart';
import 'profile_strings_ml.dart';
import 'script_purity.dart';
import 'settings_strings_en.dart';
import 'settings_strings_hi.dart';
import 'settings_strings_ml.dart';
import 'strings_en.dart';
import 'strings_hi.dart';
import 'strings_ml.dart';

/// Immutable tri-lingual value holder with strict zero-mix output.
class LocalizedText {
  final String en;
  final String ml;
  final String hi;
  const LocalizedText({required this.en, required this.ml, required this.hi});

  String resolve(BuildContext context) => byLang(resolveAppLang(context));
  String byLang(AppLang lang) => enforceScriptPurity(
        switch (lang) { AppLang.ml => ml, AppLang.hi => hi, AppLang.en => en },
        lang,
      );
}

/// Single Source of Truth for all strict zero-mix UI strings.
/// Guarantees fail-closed script purity per active locale.
class AppStrings {
  AppStrings._();

  static const Map<AppLang, Map<String, String>> _tables = {
    AppLang.en: {
      ...appStringsEn, ...appExtraStringsEn, ...appProfileStringsEn,
      ...appCheckerStringsEn, ...appFamilyTreeStringsEn,
      ...appGuestAuthStringsEn, ...appSettingsStringsEn, ...appLandingNotesStringsEn,
      ...appNotificationStringsEn, ...appCommunityStringsEn, ...appCommunityFlowStringsEn,
    },
    AppLang.ml: {
      ...appStringsMl, ...appExtraStringsMl, ...appProfileStringsMl,
      ...appCheckerStringsMl, ...appFamilyTreeStringsMl,
      ...appGuestAuthStringsMl, ...appSettingsStringsMl, ...appLandingNotesStringsMl,
      ...appNotificationStringsMl, ...appCommunityStringsMl, ...appCommunityFlowStringsMl,
    },
    AppLang.hi: {
      ...appStringsHi, ...appExtraStringsHi, ...appProfileStringsHi,
      ...appCheckerStringsHi, ...appFamilyTreeStringsHi,
      ...appGuestAuthStringsHi, ...appSettingsStringsHi, ...appLandingNotesStringsHi,
      ...appNotificationStringsHi, ...appCommunityStringsHi, ...appCommunityFlowStringsHi,
    },
  };

  /// Returns a strictly pure localized string for [key] using [context].
  static String of(BuildContext context, String key, {Map<String, String>? args}) =>
      byLang(resolveAppLang(context), key, args: args);

  /// Returns a strictly pure localized string for [key] in [lang].
  /// Never falls back to English when [lang] != [AppLang.en].
  static String byLang(AppLang lang, String key, {Map<String, String>? args}) {
    var value = _tables[lang]![key];
    if (value == null || value.isEmpty) return defaultPureFallback(lang);
    args?.forEach((k, v) => value = value!.replaceAll('{$k}', v));
    return enforceScriptPurity(value!, lang);
  }

  /// Inline tri-lingual selector enforced through [enforceScriptPurity].
  static String tr(BuildContext context, {required String en, required String ml, required String hi}) =>
      LocalizedText(en: en, ml: ml, hi: hi).resolve(context);
}
