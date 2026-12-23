import 'app_lang.dart';

final RegExp _mlScript = RegExp(r'[\u0D00-\u0D7F]+');
final RegExp _hiScript = RegExp(r'[\u0900-\u097F]+');
final RegExp _latin = RegExp(r'[A-Za-z]+');
final RegExp _techTokens = RegExp(
  r'(https?://\S+|[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}|(?:₹|Rs\.?|\$)\s?\d[\d,.]*|\b\d+(?:[.,:/\-]\d+)*%?\b)',
);
final RegExp _emptyParens = RegExp(r'\(\s*\)|\[\s*\]');
final RegExp _spaces = RegExp(r'[ \t]{2,}');
final RegExp _edgePunct = RegExp(r'^[\s\-/|:,•]+|[\s\-/|:,•]+$');
final RegExp _meaningful = RegExp(r'[\u0D00-\u0D7F\u0900-\u097FA-Za-z0-9]');

/// Pure same-language fallback used when no usable text remains.
String defaultPureFallback(AppLang lang) => switch (lang) {
  AppLang.ml => 'ലഭ്യമല്ല',
  AppLang.hi => 'अनुपलब्ध',
  AppLang.en => 'Unavailable',
};

/// Returns true if [text] contains zero disallowed scripts for [lang],
/// ignoring technical tokens (URLs, emails, currency amounts, numbers).
bool isScriptPure(String text, AppLang lang) {
  final s = text.replaceAll(_techTokens, ' ');
  return switch (lang) {
    AppLang.en => !_mlScript.hasMatch(s) && !_hiScript.hasMatch(s),
    AppLang.ml => !_hiScript.hasMatch(s) && !_latin.hasMatch(s),
    AppLang.hi => !_mlScript.hasMatch(s) && !_latin.hasMatch(s),
  };
}

/// Hard fail-closed zero-mix guard. Strips disallowed scripts while preserving
/// emails, URLs, numeric IDs/counts, and currency amounts.
/// Never falls back to English when [lang] != [AppLang.en].
String enforceScriptPurity(String text, AppLang lang, {String? fallback}) {
  if (text.isEmpty) return _safeFallback(lang, fallback);
  final tokens = <String>[];
  var masked = text.replaceAllMapped(_techTokens, (m) {
    tokens.add(m.group(0)!);
    return '\uE000${tokens.length - 1}\uE001';
  });
  masked = switch (lang) {
    AppLang.en => masked.replaceAll(_mlScript, '').replaceAll(_hiScript, ''),
    AppLang.ml => masked.replaceAll(_hiScript, '').replaceAll(_latin, ''),
    AppLang.hi => masked.replaceAll(_mlScript, '').replaceAll(_latin, ''),
  };
  var cleaned = masked
      .replaceAll(_emptyParens, '')
      .replaceAll(_spaces, ' ')
      .replaceAll(RegExp(r'\s+([,.!?])'), r'$1')
      .replaceAll(_edgePunct, '')
      .trim();
  if (!_meaningful.hasMatch(cleaned.replaceAll(RegExp(r'\uE000\d+\uE001'), ''))) {
    return _safeFallback(lang, fallback);
  }
  for (var i = 0; i < tokens.length; i++) {
    cleaned = cleaned.replaceAll('\uE000$i\uE001', tokens[i]);
  }
  return cleaned;
}

String _safeFallback(AppLang lang, String? fallback) =>
    (fallback != null && fallback.isNotEmpty && isScriptPure(fallback, lang))
        ? fallback
        : defaultPureFallback(lang);
