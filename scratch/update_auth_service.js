const fs = require('fs');
const file = 'lib/core/services/auth_service.dart';
let content = fs.readFileSync(file, 'utf8');

if (!content.includes('firebase_auth_service.dart')) {
  content = content.replace("import 'consent_service.dart';", "import 'consent_service.dart';\r\nimport 'firebase_auth_service.dart';");
}

const target = `  Future<UserCredential> signInWithPhonePassword(
    String countryCode,
    String phone,
    String password,
  ) async {
    final syntheticEmail = '$countryCode$phone@auth.kurichiyar.com';
    debugPrint('Signing in using synthetic email: $syntheticEmail');

    final credential = await _auth.signInWithEmailAndPassword(
      email: syntheticEmail,
      password: password,
    );

    if (credential.user != null) {
      await _injectConsentMetadata(credential.user!.uid);
    }
    return credential;
  }`;

const replacement = `  Future<UserCredential> signInWithPhonePassword(
    String countryCode,
    String phone,
    String password,
  ) async {
    final syntheticEmail = '$countryCode$phone@auth.kurichiyar.com';
    debugPrint('Signing in using synthetic email: $syntheticEmail');

    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: syntheticEmail,
        password: password,
      );

      if (credential.user != null) {
        await _injectConsentMetadata(credential.user!.uid);
      }
      return credential;
    } catch (_) {
      final userCred = await FirebaseAuthService.instance.signInWithEmailOrPhoneAndPassword(
        emailOrPhone: '$countryCode$phone',
        password: password,
      );
      if (userCred != null) {
        if (userCred.user != null) {
          await _injectConsentMetadata(userCred.user!.uid);
        }
        return userCred;
      }
      rethrow;
    }
  }`;

const normalizedContent = content.replace(/\r\n/g, '\n');
const normalizedTarget = target.replace(/\r\n/g, '\n');
const normalizedReplacement = replacement.replace(/\r\n/g, '\n');

if (normalizedContent.includes(normalizedTarget)) {
  const updated = normalizedContent.replace(normalizedTarget, normalizedReplacement).replace(/\n/g, '\r\n');
  fs.writeFileSync(file, updated, 'utf8');
  console.log('Successfully updated auth_service.dart');
} else {
  console.error('Target not found in auth_service.dart');
}

