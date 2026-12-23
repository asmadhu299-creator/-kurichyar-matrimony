import 'package:flutter/widgets.dart';
import '../utils/mock_data.dart';

/// Supported UI languages for strict zero-mix localization.
enum AppLang { en, ml, hi }

/// Converts a locale code or legacy language name into [AppLang].
AppLang appLangFromCode(String? raw) {
  final code = (raw ?? '').trim().toLowerCase();
  if (code == 'ml' || code.startsWith('ml_') || code == 'malayalam') {
    return AppLang.ml;
  }
  if (code == 'hi' || code.startsWith('hi_') || code == 'hindi') {
    return AppLang.hi;
  }
  return AppLang.en;
}

/// Resolves the active [AppLang] from widget context with MockData fallback.
AppLang resolveAppLang(BuildContext context) {
  final loc = Localizations.maybeLocaleOf(context);
  if (loc != null) {
    return appLangFromCode(loc.languageCode);
  }
  return appLangFromCode(MockData().appLocale.languageCode);
}

/// Resolves the active [AppLang] from current app state (non-widget callers).
AppLang activeAppLang() => appLangFromCode(MockData().appLocale.languageCode);

/// Returns ISO 639-1 language code for [lang].
String appLangCode(AppLang lang) {
  switch (lang) {
    case AppLang.ml:
      return 'ml';
    case AppLang.hi:
      return 'hi';
    case AppLang.en:
      return 'en';
  }
}

/// Returns legacy uppercase language key used by [LocalizationService].
String appLangServiceName(AppLang lang) {
  switch (lang) {
    case AppLang.ml:
      return 'MALAYALAM';
    case AppLang.hi:
      return 'HINDI';
    case AppLang.en:
      return 'ENGLISH';
  }
}
