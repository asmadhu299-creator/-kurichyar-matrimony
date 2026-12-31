/// Lightweight contact/PII sanitizer for user-generated public free text
/// (community posts, comments, feed captions, stories).
/// Preserves normal dates (e.g. `31/12/2026`) and small numeric values.
class PublicContactSanitizer {
  PublicContactSanitizer._();

  static final RegExp _cardPattern = RegExp(r'\b(?:\d[ -]*?){13,19}\b');
  static final RegExp _emailPattern =
      RegExp(r'\b[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}\b');
  static final RegExp _upiPattern = RegExp(
    r'\b[a-zA-Z0-9._\-]{1,}@(?:ybl|okaxis|okicici|oksbi|okhdfcbank|paytm|ibl|axl|apl|upi|sbi|icici|hdfc|axisbank|kotak|pnb|bob|fbl|federal|indus|airtel|jio|freecharge|slice|cred|naviaxis|postbank)\b',
    caseSensitive: false,
  );
  static final RegExp _contactLinkPattern = RegExp(
    r'(?:https?:\/\/)?(?:www\.)?(?:wa\.me|api\.whatsapp\.com|t\.me|telegram\.me|instagram\.com|instagr\.am|facebook\.com|fb\.com|fb\.me|snapchat\.com)\/[^\s]*',
    caseSensitive: false,
  );
  static final RegExp _phonePattern = RegExp(r'\+?\d[\d\s\-()]{8,}\d');
  static final RegExp _handlePattern = RegExp(
    r'(?:\b(?:whatsapp|watsapp|insta|instagram|telegram|snapchat|fb)\s*(?:id|no|num|number|:)?\s*[:\-]?\s*@?[a-zA-Z0-9._]{3,})',
    caseSensitive: false,
  );

  /// Returns `true` if [input] contains a phone number, email, UPI ID,
  /// card number, direct-contact URL, or explicit social handle.
  static bool containsDirectContact(String input) {
    final text = input.trim();
    if (text.isEmpty) return false;
    return _cardPattern.hasMatch(text) ||
        _emailPattern.hasMatch(text) ||
        _upiPattern.hasMatch(text) ||
        _contactLinkPattern.hasMatch(text) ||
        _phonePattern.hasMatch(text) ||
        _handlePattern.hasMatch(text);
  }

  /// Redacts direct contact details from public free text before persisting.
  static String redact(String input) {
    if (input.isEmpty) return input;
    return input
        .replaceAll(_cardPattern, '[കാർഡ് നമ്പർ മറച്ചു]')
        .replaceAll(_contactLinkPattern, '[ലിങ്ക് മറച്ചു]')
        .replaceAll(_emailPattern, '[ഇമെയിൽ മറച്ചു]')
        .replaceAll(_upiPattern, '[UPI മറച്ചു]')
        .replaceAll(_phonePattern, '[നമ്പർ മറച്ചു]')
        .replaceAll(_handlePattern, '[സമ്പർക്ക വിവരം മറച്ചു]')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }
}
