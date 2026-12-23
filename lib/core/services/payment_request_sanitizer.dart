import '../backend/canonical_identity.dart';

/// Helper to sanitize customer details for Cashfree API compliance.
class PaymentRequestSanitizer {
  PaymentRequestSanitizer._();

  /// Converts any customer ID or email UID into a Cashfree-safe ID
  /// (alphanumeric, _, - only, max 50 chars). Replaces @ and . with _.
  static String sanitizeCustomerId(
    String rawId, {
    String? email,
    String? authUid,
  }) {
    final cleanEmail = CanonicalIdentity.normalizeEmail(email);
    final base = (rawId.trim().isNotEmpty
            ? rawId.trim()
            : (cleanEmail.isNotEmpty
                ? cleanEmail
                : (authUid ?? 'cust_${DateTime.now().millisecondsSinceEpoch}')))
        .replaceAll('@', '_')
        .replaceAll('.', '_')
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

    final result = base.length > 48 ? base.substring(0, 48) : base;
    return result.isNotEmpty
        ? result
        : 'cust_${DateTime.now().millisecondsSinceEpoch}';
  }

  /// Extracts clean 10-digit phone number.
  static String sanitizePhone(String? rawPhone) {
    if (rawPhone == null || rawPhone.trim().isEmpty) return '9999999999';
    final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 10) {
      return digits.substring(digits.length - 10);
    }
    return digits.length == 10 ? digits : '9999999999';
  }

  /// Sanitizes customer email.
  static String sanitizeEmail(String? rawEmail, {String? fallbackUid}) {
    final clean = CanonicalIdentity.normalizeEmail(rawEmail);
    if (clean.isNotEmpty && CanonicalIdentity.isRealEmail(clean)) {
      return clean;
    }
    final uid = (fallbackUid ?? 'user').replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    return '$uid@kurichiyarmatrimony.app';
  }
}
