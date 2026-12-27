import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/services/email_otp_dispatcher.dart';

void main() {
  group('EmailOtpDispatcher error formatting', () {
    test('returns clean Malayalam message for HTML 404 without raw HTML', () {
      const html404 =
          '<html><head><title>404 Page not found</title></head>'
          '<body>The requested URL was not found on this server.</body></html>';
      final result = EmailOtpDispatcher.formatHttpError(
        404,
        html404,
        contentType: 'text/html; charset=UTF-8',
      );

      expect(result, contains('404'));
      expect(result.toLowerCase(), isNot(contains('<html')));
      expect(result.toLowerCase(), isNot(contains('</html>')));
      expect(result.toLowerCase(), isNot(contains('<title>')));
    });

    test('returns clean Malayalam message for HTTP 200 HTML fallback', () {
      const html200 = '<!doctype html><html><head></head><body>App</body></html>';
      final result = EmailOtpDispatcher.formatHttpError(
        200,
        html200,
        contentType: 'text/html; charset=utf-8',
      );

      expect(result, contains('200'));
      expect(result, isNot(contains('<')));
      expect(result, isNot(contains('>')));
    });

    test('returns clean Malayalam message for HTML 502 error', () {
      final result = EmailOtpDispatcher.formatHttpError(
        502,
        '<html><title>Bad Gateway</title></html>',
        contentType: 'text/html',
      );

      expect(result, contains('502'));
      expect(result, isNot(contains('<html')));
    });

    test('preserves clean JSON API error message', () {
      final result = EmailOtpDispatcher.formatHttpError(
        400,
        '{"success":false,"error":"email and otp are required"}',
        contentType: 'application/json',
      );

      expect(result, 'email and otp are required');
    });

    test('sanitizeErrorMessage strips raw HTML from fallback strings', () {
      const raw =
          'HTTP 404: <html><head><title>404 Page not found</title></head></html>';
      final result = EmailOtpDispatcher.sanitizeErrorMessage(raw);

      expect(result, contains('404'));
      expect(result.toLowerCase(), isNot(contains('<html')));
    });

    test('sanitizeErrorMessage returns connectivity hint when empty', () {
      expect(
        EmailOtpDispatcher.sanitizeErrorMessage(''),
        'ഇന്റർനെറ്റ് കണക്ഷൻ പരിശോധിക്കുക',
      );
    });
  });
}
