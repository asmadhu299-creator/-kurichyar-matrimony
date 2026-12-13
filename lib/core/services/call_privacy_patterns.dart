import '../utils/chat_filter.dart';

/// Violation detected by [CallPrivacyGuardService] during an active call.
class PrivacyViolation {
  final String category;
  final String reasonEn;
  final String reasonMl;
  final String matchedText;

  const PrivacyViolation({
    required this.category,
    required this.reasonEn,
    required this.reasonMl,
    required this.matchedText,
  });
}

/// Bilingual (English + Malayalam + Manglish) voice transcript privacy detector.
class CallPrivacyPatterns {
  CallPrivacyPatterns._();

  static final RegExp _digitSeq = RegExp(r'(?:\+?\d[\s\-.,]*){6,}');
  static final RegExp _contactIntent = RegExp(
    r'(?:phone\s*number|mobile\s*number|my\s*number|call\s*number|contact\s*number|ഫോൺ\s*നമ്പർ|മൊബൈൽ\s*നമ്പർ|എന്റെ\s*നമ്പർ|നമ്പർ\s*(?:എടുക്കൂ|തരാം)|number\s*tharam)',
    caseSensitive: false,
  );
  static final RegExp _socialKeywords = RegExp(
    r'(?:\b(?:whatsapp|watsapp|whats\s*app|instagram|instgram|insta|facebook|telegram|snapchat|gmail|social\s*media|fb\s*id|ig\s*id|sc\s*id|insta\s*id|snap\s*id|email\s*id|user\s*id|my\s*id|dm\s*me|ping\s*me)\b|വാട്സാപ്പ്|വാട്സ്ആപ്പ്|വാട്സപ്പ്|വാട്ട്സാപ്പ്|ഇൻസ്റ്റാഗ്രാം|ഇൻസ്റ്റാ|ഇൻസ്റ്റ|ഫേസ്ബുക്ക്|എഫ്ബി|ടെലിഗ്രാം|സ്നാപ്ചാറ്റ്|ജിമെയിൽ|ഇമെയിൽ|സോഷ്യൽ\s*മീഡിയ|ഐഡി\s*(?:തരാം|എടുക്കൂ)|എന്റെ\s*ഐഡി)',
    caseSensitive: false,
  );
  static const Map<String, String> _wordToDigit = {
    'zero': '0', 'oh': '0', 'one': '1', 'two': '2', 'three': '3', 'four': '4',
    'five': '5', 'six': '6', 'seven': '7', 'eight': '8', 'nine': '9',
    'poojyam': '0', 'onnu': '1', 'randu': '2', 'moonnu': '3', 'naalu': '4',
    'anju': '5', 'aaru': '6', 'ezhu': '7', 'ettu': '8', 'onpathu': '9', 'ompathu': '9',
    'പൂജ്യം': '0', 'ഒന്ന്': '1', 'രണ്ട്': '2', 'രണ്ടു': '2', 'മൂന്ന്': '3', 'മൂന്നു': '3',
    'നാല്': '4', 'നാലു': '4', 'അഞ്ച്': '5', 'അഞ്ചു': '5', 'ആറ്': '6', 'ആറു': '6',
    'ഏഴ്': '7', 'ഏഴു': '7', 'എട്ട്': '8', 'എട്ടു': '8', 'ഒൻപത്': '9', 'ഒമ്പത്': '9',
  };

  /// Masks phone-like digits inside display names so numbers remain hidden.
  static String redactPhoneFromName(String rawName) {
    final clean = rawName.trim();
    if (clean.isEmpty) return 'Kurichiyar Member';
    final normalized = _normalizeMalayalamDigits(clean);
    final digitsOnly = normalized.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.length >= 7) return 'Kurichiyar Member';
    return clean;
  }

  /// Evaluates spoken/transcribed [text] in English, Manglish, or Malayalam.
  static PrivacyViolation? detect(String text) {
    final normalized = _normalizeMalayalamDigits(text.trim());
    if (normalized.isEmpty) return null;

    final chatResult = ChatFilter.validateMessage(normalized);
    if (chatResult.isBlocked) {
      return PrivacyViolation(
        category: chatResult.category,
        reasonEn: chatResult.reasonEn,
        reasonMl: chatResult.reasonMl,
        matchedText: chatResult.matchedText,
      );
    }

    final socialMatch = _socialKeywords.firstMatch(normalized);
    if (socialMatch != null) {
      return PrivacyViolation(
        category: 'social_media',
        reasonEn: 'Social media handle or external ID detected during call.',
        reasonMl: 'സോഷ്യൽ മീഡിയ പേരോ ഐഡിയോ പങ്കുവെക്കാൻ അനുവാദമില്ല.',
        matchedText: socialMatch.group(0) ?? '',
      );
    }

    final digitMatch = _digitSeq.firstMatch(normalized);
    final spokenDigitCount = _countSpokenDigits(normalized);
    if (digitMatch != null || spokenDigitCount >= 5 || (_contactIntent.hasMatch(normalized) && spokenDigitCount >= 3)) {
      return PrivacyViolation(
        category: 'phone',
        reasonEn: 'Phone number or digit sequence detected during call.',
        reasonMl: 'കോളിൽ ഫോൺ നമ്പറോ അക്കങ്ങളോ പറയുന്നത് സുരക്ഷാ കാരണങ്ങളാൽ അനുവദനീയമല്ല.',
        matchedText: digitMatch?.group(0) ?? 'digits:$spokenDigitCount',
      );
    }
    return null;
  }

  static String _normalizeMalayalamDigits(String input) {
    const ml = '൦൧൨൩൪൫൬൭൮൯';
    var out = input;
    for (var i = 0; i < ml.length; i++) {
      out = out.replaceAll(ml[i], '$i');
    }
    return out;
  }

  static int _countSpokenDigits(String input) {
    final tokens = input.toLowerCase().split(RegExp(r'[\s,.\-:/]+'));
    var count = 0;
    for (final raw in tokens) {
      if (raw.isEmpty) continue;
      if (RegExp(r'^\+?\d+$').hasMatch(raw)) {
        count += raw.replaceAll('+', '').length;
      } else if (_wordToDigit.containsKey(raw)) {
        count++;
      }
    }
    return count;
  }
}
