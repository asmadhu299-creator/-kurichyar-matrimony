/// Represents the result of validating a chat message for prohibited contact information.
class ProhibitedContentResult {
  final bool isBlocked;
  final String category; // 'phone', 'email', 'instagram', 'social_media', 'link'
  final String reasonEn;
  final String reasonMl;
  final String matchedText;

  const ProhibitedContentResult({
    required this.isBlocked,
    this.category = '',
    this.reasonEn = '',
    this.reasonMl = '',
    this.matchedText = '',
  });

  static const ProhibitedContentResult clean =
      ProhibitedContentResult(isBlocked: false);
}

class ChatFilter {
  // ── 1. Phone Number Detection ──────────────────────────────────────────

  /// Standard phone numbers or sequences of 10+ digits separated by spaces, dots, dashes, slashes
  static final RegExp _phoneDigitsPattern = RegExp(
    r'(?:\+?[\d][\s\-./\(\)]*){10,}',
  );

  /// Indian mobile number pattern: 10 digits starting with 6, 7, 8, or 9
  static final RegExp _indianMobilePattern = RegExp(
    r'(?:(?:\+|00)91[\s\-]*)?[6-9]\d{4}[\s\-]*\d{5}',
  );

  /// Disguised numbers separated by spaces: e.g. "9 8 7 6 5 4 3 2 1 0"
  static final RegExp _spacedDigitsPattern = RegExp(
    r'\b(?:\d[\s\-_.]*){10,}\b',
  );

  /// Keywords indicating phone numbers followed by numbers
  static final RegExp _phoneKeywordPattern = RegExp(
    r'\b(?:call|contact|ph|phone|mob|mobile|call\s*me|num|number|nambar|വാട്സാപ്പ്|ഫോൺ)\b\s*[:\-\s=]?\s*[\d\s\-+]{6,}',
    caseSensitive: false,
  );

  // ── 2. Email Address Detection ─────────────────────────────────────────

  /// Standard email pattern
  static final RegExp _emailRegex = RegExp(
    r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
    caseSensitive: false,
  );

  /// Disguised emails: e.g. "user [at] gmail [dot] com" or "user(at)gmail(dot)com"
  static final RegExp _disguisedEmailRegex = RegExp(
    r'[a-zA-Z0-9._%+-]+\s*(?:@|\[at\]|\(at\)|\bat\b)\s*[a-zA-Z0-9.-]+\s*(?:\.|\[dot\]|\(dot\)|\bdot\b)\s*(?:com|in|org|net|co|io|me|gov|edu)',
    caseSensitive: false,
  );

  // ── 3. Instagram Handles & Links ───────────────────────────────────────

  /// Instagram profile URLs
  static final RegExp _instagramUrlPattern = RegExp(
    r'(?:https?:\/\/)?(?:www\.)?instagram\.com\/[a-zA-Z0-9_.-]+',
    caseSensitive: false,
  );

  /// Instagram keywords followed by handles: e.g. "insta: rahul_k", "ig: rahul", "instagram id: rahul"
  static final RegExp _instagramKeywordPattern = RegExp(
    r'\b(?:insta|instagram|ig)\b\s*(?:id|handle|acc|account|profile)?\s*[:\-\s=]\s*@?([a-zA-Z0-9_.-]{3,30})',
    caseSensitive: false,
  );

  /// Instagram / Twitter handles with @ symbol (e.g. "@rahul_2024")
  static final RegExp _atHandlePattern = RegExp(
    r'(?<!\w)@[a-zA-Z0-9_.-]{3,30}\b',
  );

  // ── 4. Social Media IDs & External Links ───────────────────────────────

  /// WhatsApp links and mentions
  static final RegExp _whatsappPattern = RegExp(
    r'(?:wa\.me\/\+?\d+|api\.whatsapp\.com|\b(?:whatsapp|watsapp|whats\s*app|wp)\b\s*(?:num|number|id|me)?\s*[:\-\s=]?\s*(?:\+?\d+|@?[a-zA-Z0-9_.-]+))',
    caseSensitive: false,
  );

  /// Telegram links and handles
  static final RegExp _telegramPattern = RegExp(
    r'(?:t\.me\/[a-zA-Z0-9_.-]+|\btelegram\b\s*(?:id|handle|username)?\s*[:\-\s=]\s*@?[a-zA-Z0-9_.-]+)',
    caseSensitive: false,
  );

  /// Snapchat links and handles
  static final RegExp _snapchatPattern = RegExp(
    r'(?:snapchat\.com\/[a-zA-Z0-9_.-]+|\b(?:snapchat|snap|sc)\b\s*(?:id|handle|username)?\s*[:\-\s=]\s*@?[a-zA-Z0-9_.-]+)',
    caseSensitive: false,
  );

  /// Facebook links and handles
  static final RegExp _facebookPattern = RegExp(
    r'(?:(?:facebook|fb)\.com\/[a-zA-Z0-9_.-]+|\b(?:facebook|fb)\b\s*(?:id|profile)?\s*[:\-\s=]\s*@?[a-zA-Z0-9_.-]+)',
    caseSensitive: false,
  );

  /// General external URLs
  static final RegExp _urlRegex = RegExp(
    r'(https?:\/\/)?(www\.)?[-a-zA-Z0-9@:%._\+~#=]{1,256}\.[a-zA-Z0-9()]{1,6}\b([-a-zA-Z0-9()@:%_\+.~#?&//=]*)',
    caseSensitive: false,
  );

  /// Prohibited explicit social sharing intents
  static final List<String> _explicitSharingPhrases = [
    'my insta',
    'my instagram',
    'my snap',
    'my snapchat',
    'my telegram',
    'my whatsapp',
    'my number',
    'dm me on insta',
    'dm on ig',
    'ping on whatsapp',
    'message me on whatsapp',
    'contact me on',
    'call me on',
    'send req on insta',
  ];

  // ── Main Validation Method ─────────────────────────────────────────────

  /// Validates [text] and returns a detailed [ProhibitedContentResult].
  static ProhibitedContentResult validateMessage(String text) {
    if (text.trim().isEmpty) return ProhibitedContentResult.clean;

    final trimmed = text.trim();
    final lower = trimmed.toLowerCase();

    // 1. Email check (standard & disguised)
    final emailMatch = _emailRegex.firstMatch(trimmed);
    if (emailMatch != null) {
      return ProhibitedContentResult(
        isBlocked: true,
        category: 'email',
        reasonEn: 'Email address sharing is prohibited.',
        reasonMl: 'ഇമെയിൽ വിലാസങ്ങൾ പങ്കുവെക്കുന്നത് അനുവദനീയമല്ല.',
        matchedText: emailMatch.group(0) ?? '',
      );
    }

    final disguisedEmailMatch = _disguisedEmailRegex.firstMatch(trimmed);
    if (disguisedEmailMatch != null) {
      return ProhibitedContentResult(
        isBlocked: true,
        category: 'email',
        reasonEn: 'Disguised email address detected.',
        reasonMl: 'ഇമെയിൽ വിലാസം കണ്ടെത്തപ്പെട്ടു.',
        matchedText: disguisedEmailMatch.group(0) ?? '',
      );
    }

    // 2. Phone number check
    final indianMatch = _indianMobilePattern.firstMatch(trimmed);
    if (indianMatch != null) {
      return ProhibitedContentResult(
        isBlocked: true,
        category: 'phone',
        reasonEn: 'Phone number sharing is prohibited.',
        reasonMl: 'ഫോൺ നമ്പറുകൾ നേരിട്ട് പങ്കുവെക്കുന്നത് അനുവദനീയമല്ല.',
        matchedText: indianMatch.group(0) ?? '',
      );
    }

    final phoneDigitsMatch = _phoneDigitsPattern.firstMatch(trimmed);
    if (phoneDigitsMatch != null) {
      final rawDigits = phoneDigitsMatch.group(0)!.replaceAll(RegExp(r'\D'), '');
      if (rawDigits.length >= 10) {
        return ProhibitedContentResult(
          isBlocked: true,
          category: 'phone',
          reasonEn: 'Phone number sharing is prohibited.',
          reasonMl: 'ഫോൺ നമ്പറുകൾ നേരിട്ട് പങ്കുവെക്കുന്നത് അനുവദനീയമല്ല.',
          matchedText: phoneDigitsMatch.group(0) ?? '',
        );
      }
    }

    final spacedDigitsMatch = _spacedDigitsPattern.firstMatch(trimmed);
    if (spacedDigitsMatch != null) {
      final rawDigits = spacedDigitsMatch.group(0)!.replaceAll(RegExp(r'\D'), '');
      if (rawDigits.length >= 10) {
        return ProhibitedContentResult(
          isBlocked: true,
          category: 'phone',
          reasonEn: 'Disguised phone number detected.',
          reasonMl: 'ഫോൺ നമ്പർ കണ്ടെത്തപ്പെട്ടു.',
          matchedText: spacedDigitsMatch.group(0) ?? '',
        );
      }
    }

    final phoneKeywordMatch = _phoneKeywordPattern.firstMatch(trimmed);
    if (phoneKeywordMatch != null) {
      final rawDigits = phoneKeywordMatch.group(0)!.replaceAll(RegExp(r'\D'), '');
      if (rawDigits.length >= 6) {
        return ProhibitedContentResult(
          isBlocked: true,
          category: 'phone',
          reasonEn: 'Phone/contact detail sharing is prohibited.',
          reasonMl: 'ഫോൺ അല്ലെങ്കിൽ കോൺടാക്റ്റ് വിവരങ്ങൾ പങ്കുവെക്കാൻ അനുവാദമില്ല.',
          matchedText: phoneKeywordMatch.group(0) ?? '',
        );
      }
    }

    // 3. Instagram check
    final instaUrlMatch = _instagramUrlPattern.firstMatch(trimmed);
    if (instaUrlMatch != null) {
      return ProhibitedContentResult(
        isBlocked: true,
        category: 'instagram',
        reasonEn: 'Instagram link sharing is prohibited.',
        reasonMl: 'Instagram ലിങ്കുകൾ പങ്കുവെക്കുന്നത് അനുവദനീയമല്ല.',
        matchedText: instaUrlMatch.group(0) ?? '',
      );
    }

    final instaKeywordMatch = _instagramKeywordPattern.firstMatch(trimmed);
    if (instaKeywordMatch != null) {
      return ProhibitedContentResult(
        isBlocked: true,
        category: 'instagram',
        reasonEn: 'Instagram handle sharing is prohibited.',
        reasonMl: 'Instagram ഐഡികൾ പങ്കുവെക്കുന്നത് അനുവദനീയമല്ല.',
        matchedText: instaKeywordMatch.group(0) ?? '',
      );
    }

    final atHandleMatch = _atHandlePattern.firstMatch(trimmed);
    if (atHandleMatch != null) {
      return ProhibitedContentResult(
        isBlocked: true,
        category: 'instagram',
        reasonEn: 'Social media handle (@username) detected.',
        reasonMl: 'സോഷ്യൽ മീഡിയ ഹാൻഡിൽ (@) കണ്ടെത്തപ്പെട്ടു.',
        matchedText: atHandleMatch.group(0) ?? '',
      );
    }

    // 4. WhatsApp / Telegram / Snapchat / Facebook
    final waMatch = _whatsappPattern.firstMatch(trimmed);
    if (waMatch != null) {
      return ProhibitedContentResult(
        isBlocked: true,
        category: 'social_media',
        reasonEn: 'WhatsApp sharing is prohibited.',
        reasonMl: 'WhatsApp വിവരങ്ങൾ പങ്കുവെക്കാൻ അനുവാദമില്ല.',
        matchedText: waMatch.group(0) ?? '',
      );
    }

    final tgMatch = _telegramPattern.firstMatch(trimmed);
    if (tgMatch != null) {
      return ProhibitedContentResult(
        isBlocked: true,
        category: 'social_media',
        reasonEn: 'Telegram ID sharing is prohibited.',
        reasonMl: 'Telegram ഐഡി പങ്കുവെക്കാൻ അനുവാദമില്ല.',
        matchedText: tgMatch.group(0) ?? '',
      );
    }

    final snapMatch = _snapchatPattern.firstMatch(trimmed);
    if (snapMatch != null) {
      return ProhibitedContentResult(
        isBlocked: true,
        category: 'social_media',
        reasonEn: 'Snapchat ID sharing is prohibited.',
        reasonMl: 'Snapchat ഐഡി പങ്കുവെക്കാൻ അനുവാദമില്ല.',
        matchedText: snapMatch.group(0) ?? '',
      );
    }

    final fbMatch = _facebookPattern.firstMatch(trimmed);
    if (fbMatch != null) {
      return ProhibitedContentResult(
        isBlocked: true,
        category: 'social_media',
        reasonEn: 'Facebook profile sharing is prohibited.',
        reasonMl: 'Facebook പ്രൊഫൈൽ പങ്കുവെക്കാൻ അനുവാദമില്ല.',
        matchedText: fbMatch.group(0) ?? '',
      );
    }

    // 5. Explicit phrases
    for (final phrase in _explicitSharingPhrases) {
      if (lower.contains(phrase)) {
        return ProhibitedContentResult(
          isBlocked: true,
          category: 'social_media',
          reasonEn: 'Social media or contact sharing phrase detected.',
          reasonMl: 'സോഷ്യൽ മീഡിയ അല്ലെങ്കിൽ കോൺടാക്റ്റ് പങ്കുവെക്കൽ കണ്ടെത്തപ്പെട്ടു.',
          matchedText: phrase,
        );
      }
    }

    // 6. External link check
    final urlMatch = _urlRegex.firstMatch(trimmed);
    if (urlMatch != null) {
      return ProhibitedContentResult(
        isBlocked: true,
        category: 'link',
        reasonEn: 'External link sharing is prohibited.',
        reasonMl: 'ബാഹ്യ വെബ്സൈറ്റ് ലിങ്കുകൾ പങ്കുവെക്കാൻ അനുവാദമില്ല.',
        matchedText: urlMatch.group(0) ?? '',
      );
    }

    return ProhibitedContentResult.clean;
  }

  /// Returns true if the text contains any prohibited contact information.
  static bool hasProhibitedContent(String text) {
    return validateMessage(text).isBlocked;
  }

  /// Filters the given [text] by replacing sensitive contact information with placeholders.
  static String filter(String text) {
    if (text.isEmpty) return text;

    String filteredText = text;

    // 1. Mask Email Addresses
    filteredText = filteredText.replaceAll(_emailRegex, '[EMAIL REMOVED]');
    filteredText =
        filteredText.replaceAll(_disguisedEmailRegex, '[EMAIL REMOVED]');

    // 2. Mask Phone Numbers
    filteredText = filteredText.replaceAllMapped(_phoneDigitsPattern, (match) {
      final digits = match.group(0)!.replaceAll(RegExp(r'\D'), '');
      if (digits.length >= 10) {
        return '[PHONE REMOVED]';
      }
      return match.group(0)!;
    });

    // 3. Mask Handles & Links
    filteredText = filteredText.replaceAll(_atHandlePattern, '[HANDLE REMOVED]');
    filteredText = filteredText.replaceAll(_urlRegex, '[LINK REMOVED]');

    return filteredText;
  }
}
