import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Shared helper for Cashfree environment resolution, diagnostics, and Malayalam errors.
class CashfreePaymentHelper {
  CashfreePaymentHelper._();

  /// Loads `.env` safely if not yet initialized.
  static Future<void> ensureEnvLoaded() async {
    try {
      if (!dotenv.isInitialized) {
        await dotenv.load(fileName: '.env');
      }
    } catch (_) {}
  }

  /// Reads an environment variable cleanly without quotes/whitespace or throwing.
  static String? safeGetEnv(String key) {
    try {
      if (!dotenv.isInitialized) return null;
      var val = dotenv.env[key]?.trim();
      if (val == null) return null;
      if (val.length >= 2 &&
          ((val.startsWith('"') && val.endsWith('"')) ||
              (val.startsWith("'") && val.endsWith("'")))) {
        val = val.substring(1, val.length - 1).trim();
      }
      return val;
    } catch (_) {
      return null;
    }
  }

  /// Resolves `PRODUCTION` (`true`) vs `SANDBOX` (`false`), guarding key prefix mismatches.
  /// Never reads `CASHFREE_SECRET_KEY` from client `.env` assets; server responses determine mode.
  static bool resolveIsProduction({
    bool? explicitIsProduction,
    String? envSetting,
    String? appId,
    String? secretKey,
  }) {
    if (explicitIsProduction != null) return explicitIsProduction;
    final cleanSecret = (secretKey ?? '').trim();
    final cleanId = (appId ?? safeGetEnv('CASHFREE_APP_ID') ?? '').trim();
    if (cleanSecret.startsWith('cfsk_ma_prod_')) return true;
    if (cleanSecret.startsWith('cfsk_ma_test_') || cleanId.toUpperCase().startsWith('TEST')) {
      return false;
    }
    final cleanEnv = (envSetting ?? safeGetEnv('CASHFREE_ENVIRONMENT') ?? 'SANDBOX')
        .trim()
        .toUpperCase();
    return cleanEnv == 'PROD' || cleanEnv == 'PRODUCTION';
  }

  /// Builds a redacted config diagnostic summary for `debugPrint` (never exposes secrets).
  static String redactConfigDiagnostic({
    required String envSetting,
    required String appId,
    required String secretKey,
    required bool isProd,
  }) {
    final idMode = appId.isEmpty
        ? 'missing'
        : (appId.toUpperCase().startsWith('TEST') ? 'TEST(len=${appId.length})' : 'LIVE(len=${appId.length})');
    final secMode = secretKey.isEmpty
        ? 'missing'
        : (secretKey.startsWith('cfsk_ma_prod_')
            ? 'PROD(len=${secretKey.length})'
            : (secretKey.startsWith('cfsk_ma_test_') ? 'TEST(len=${secretKey.length})' : 'SET(len=${secretKey.length})'));
    return 'env=${envSetting.isEmpty ? "unset" : envSetting}, stage=${isProd ? "PRODUCTION" : "SANDBOX"}, appId=$idMode, secret=$secMode';
  }

  /// Resolves checkout stage using the backend order response first, falling back safely.
  static bool resolveOrderIsProduction(
    Map<String, dynamic>? orderData, {
    bool? fallbackIsProduction,
  }) {
    final serverEnv = orderData?['environment']?.toString().trim().toUpperCase();
    if (serverEnv == 'PROD' || serverEnv == 'PRODUCTION') return true;
    if (serverEnv == 'SANDBOX' || serverEnv == 'TEST') return false;
    return fallbackIsProduction ?? resolveIsProduction();
  }

  /// Extracts a human-readable error message from Cashfree or Supabase proxy JSON responses.
  static String? extractErrorFromBody(dynamic decoded) {
    if (decoded is Map) {
      final direct = decoded['error'] ?? decoded['message'];
      if (direct != null && direct.toString().trim().isNotEmpty) {
        return direct.toString().trim();
      }
      final nested = decoded['cashfree_error'] ?? decoded['data'];
      if (nested is Map) {
        final inner = nested['message'] ?? nested['error'];
        if (inner != null && inner.toString().trim().isNotEmpty) {
          return inner.toString().trim();
        }
      }
    }
    return null;
  }

  /// Builds a secret-free debug summary (`stage`, HTTP status, error code/type/message) for logs.
  static String buildDebugDiagnostic({
    required String stage,
    int? statusCode,
    dynamic decoded,
    String? fallbackMessage,
  }) {
    final parts = <String>[stage];
    if (statusCode != null) parts.add('HTTP $statusCode');
    if (decoded is Map) {
      final cfErr = decoded['cashfree_error'] is Map ? decoded['cashfree_error'] as Map : decoded;
      final code = cfErr['code']?.toString().trim();
      final type = cfErr['type']?.toString().trim();
      final msg = extractErrorFromBody(decoded);
      if (code != null && code.isNotEmpty) parts.add('code=$code');
      if (type != null && type.isNotEmpty) parts.add('type=$type');
      if (msg != null && msg.isNotEmpty) parts.add('msg=$msg');
    } else if (fallbackMessage != null && fallbackMessage.trim().isNotEmpty) {
      parts.add('msg=${fallbackMessage.trim()}');
    }
    return parts.join(' | ');
  }

  /// Safe email formatter so Cashfree PG never rejects spaces/malformed emails.
  static String sanitizeCustomerEmail(String? rawEmail, String fallbackId) {
    final candidate = (rawEmail ?? '').trim().replaceAll(RegExp(r'\s+'), '');
    if (RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$').hasMatch(candidate)) {
      return candidate;
    }
    final cleanId = sanitizeOrderId(fallbackId, 'member');
    return '$cleanId@kurichiyarmatrimony.in';
  }

  /// Returns true when the error reflects Cashfree / proxy credential authentication failure.
  static bool isAuthenticationError(String? rawError) {
    final lower = (rawError ?? '').toLowerCase();
    return lower.contains('authentication failed') ||
        lower.contains('authentication_error') ||
        lower.contains('invalid client') ||
        lower.contains('credentials expired') ||
        lower.contains('http 401');
  }

  /// Converts raw English gateway/network failures into clean user-facing Malayalam.
  static String toMalayalamErrorMessage(String? rawError, {String? debugDetail}) {
    final clean = (rawError ?? '').trim();
    final lower = clean.toLowerCase();
    if (isAuthenticationError(clean)) {
      return 'ഓൺലൈൻ പേയ്‌മെന്റ് സേവനം ഇപ്പോൾ ലഭ്യമല്ല (ഗേറ്റ്‌വേ സ്ഥിരീകരണം പരാജയപ്പെട്ടു). '
          'പേയ്‌മെന്റ് ഇല്ലാതെ തന്നെ നിങ്ങൾക്ക് സാധാരണ സൗജന്യ രജിസ്ട്രേഷൻ തുടരാവുന്നതാണ്.';
    }
    if (lower.contains('timed out') || lower.contains('timeout')) {
      return 'പേയ്‌മെന്റ് സെർവറിൽ നിന്ന് മറുപടി ലഭിക്കാൻ സമയമെടുക്കുന്നു. '
          'ദയവായി ഇന്റർനെറ്റ് പരിശോധിച്ച് വീണ്ടും ശ്രമിക്കുക.';
    }
    if (lower.contains('network') || lower.contains('socket') || lower.contains('clientexception')) {
      return 'ഇന്റർനെറ്റ് തടസ്സം കാരണം പേയ്‌മെന്റ് തുടങ്ങാൻ സാധിച്ചില്ല. ദയവായി വീണ്ടും ശ്രമിക്കുക.';
    }
    if (lower.contains('cancelled') || lower.contains('canceled')) {
      return 'പേയ്‌മെന്റ് ഉപയോക്താവ് റദ്ദാക്കി.';
    }
    if (clean.isEmpty) {
      return 'പേയ്‌മെന്റ് പൂർത്തിയാക്കാൻ സാധിച്ചില്ല. ദയവായി വീണ്ടും ശ്രമിക്കുക.';
    }
    if (RegExp(r'[\u0D00-\u0D7F]').hasMatch(clean)) return clean;
    return 'പേയ്‌മെന്റ് പൂർത്തിയാക്കാൻ സാധിച്ചില്ല. ദയവായി അല്പം കഴിഞ്ഞ് വീണ്ടും ശ്രമിക്കുക.';
  }

  /// Sanitizes and clamps IDs to Cashfree's 45-character limit.
  static String sanitizeOrderId(String? raw, String fallback) {
    final clean = (raw != null && raw.trim().isNotEmpty ? raw.trim() : fallback)
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return clean.length > 45 ? clean.substring(0, 45) : clean;
  }
}
