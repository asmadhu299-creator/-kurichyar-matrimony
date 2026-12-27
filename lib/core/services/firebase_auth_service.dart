import 'package:firebase_auth/firebase_auth.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../features/auth/forgot_password_screen.dart';
import 'main_screen_access_guard.dart';

/// Firebase Phone Authentication Service for Kurichiyar Matrimony
/// Supports SMS OTP verification, test phone numbers, auto-formatting (+91),
/// cross-platform Web confirmation, auto-retrieval, and comprehensive error mapping.
class FirebaseAuthService {
  static final FirebaseAuthService _singleton = FirebaseAuthService._internal();
  factory FirebaseAuthService() => _singleton;
  FirebaseAuthService._internal();

  static FirebaseAuthService get instance => _singleton;

  FirebaseAuth? _customAuth;
  FirebaseAuth get _auth {
    try {
      return _customAuth ?? FirebaseAuth.instance;
    } catch (_) {
      return _customAuth ?? FirebaseAuth.instance;
    }
  }

  @visibleForTesting
  void setCustomAuthForTesting(FirebaseAuth? auth) {
    _customAuth = auth;
  }

  String? _verificationId;
  String? get currentVerificationId => _verificationId;

  int? _resendToken;
  int? get currentResendToken => _resendToken;

  ConfirmationResult? _webConfirmationResult;

  /// Sanitizes and standardizes phone number to international E.164 format (+91XXXXXXXXXX)
  static String formatE164(String input) {
    String clean = input.replaceAll(RegExp(r'\D'), '');
    if (clean.isEmpty) return '';
    if (input.trimLeft().startsWith('+')) return '+$clean';

    // Strip leading 91 if full 12 digits
    if (clean.startsWith('91') && clean.length == 12) {
      clean = clean.substring(2);
    }
    // Strip leading 0 if 11 digits
    else if (clean.startsWith('0') && clean.length == 11) {
      clean = clean.substring(1);
    }
    // If longer than 10 digits, take trailing 10 digits
    else if (clean.length > 10) {
      clean = clean.substring(clean.length - 10);
    }

    if (clean.length == 10) {
      return '+91$clean';
    }

    return '+$clean';
  }

  /// Translates Firebase Auth error codes into human-friendly explanations
  static String getReadableErrorMessage(dynamic error) {
    final str = error.toString();
    if (str.contains('SMS unable to be sent until this region enabled') ||
        str.toLowerCase().contains('region') ||
        str.contains('blocked-by-policy')) {
      return 'ഫയർബേസ് കൺസോളിൽ ഇന്ത്യ (+91) റീജിയനിലേക്ക് SMS അയക്കാനുള്ള അനുമതി എനേബിൾ ചെയ്തിട്ടില്ല (SMS Region Policy: India +91 not enabled). Firebase Console -> Authentication -> Settings -> SMS Region Policy ൽ India (+91) Allow ചെയ്യുക.';
    }

    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'sms-region-not-allowed':
        case 'blocked-by-policy':
          return 'ഫയർബേസ് കൺസോളിൽ ഇന്ത്യ (+91) റീജിയനിലേക്ക് SMS അയക്കാനുള്ള അനുമതി എനേബിൾ ചെയ്തിട്ടില്ല (SMS Region Policy: India +91 not enabled). Firebase Console -> Authentication -> Settings -> SMS Region Policy ൽ India (+91) Allow ചെയ്യുക.';
        case 'invalid-phone-number':
          return 'നൽകിയ ഫോൺ നമ്പർ അസാധുവാണ് (+91 ഉൾപ്പെടെ കൃത്യമായി നൽകുക). Invalid phone number format.';
        case 'missing-client-identifier':
        case 'app-not-authorized':
          return 'ആപ്പ് ഫയർബേസ് കൺസോളിൽ അംഗീകരിച്ചിട്ടില്ല. SHA-1 ഫിംഗർപ്രിന്റ് ചേർത്തിട്ടുണ്ടോ എന്ന് പരിശോധിക്കുക (App not authorized / missing SHA-1).';
        case 'quota-exceeded':
          return 'ഇന്നത്തെ സൗജന്യ എസ്എംഎസ് ക്വാട്ട കഴിഞ്ഞു (SMS quota exceeded). ടെസ്റ്റ് ഫോൺ നമ്പറുകൾ ഉപയോഗിക്കുക.';
        case 'too-many-requests':
          return 'കൂടുതൽ തവണ ശ്രമിച്ചു. അല്പം കഴിഞ്ഞ് വീണ്ടും ശ്രമിക്കുക (Too many requests / rate limited).';
        case 'invalid-verification-code':
          return 'നൽകിയ ഒടിപി തെറ്റാണ്. ദയവായി പരിശോധിക്കുക (Invalid OTP code).';
        case 'session-expired':
          return 'ഒടിപിയുടെ കാലാവധി കഴിഞ്ഞു. പുതിയ ഒടിപി ആവശ്യപ്പെടുക (OTP session expired).';
        case 'invalid-app-credential':
        case 'missing-app-credential':
        case 'captcha-check-failed':
          return 'reCAPTCHA അല്ലെങ്കിൽ ബ്രൗസർ പരിശോധന പൂർത്തിയായിട്ടില്ല. ദയവായി പേജ് റീഫ്രഷ് ചെയ്യുക അല്ലെങ്കിൽ ഇ-മെയിൽ/പാസ്‌വേഡ് ലോഗിൻ ഉപയോഗിക്കുക (reCAPTCHA / App Credential Check Failed).';
        case 'email-already-in-use':
          return 'ഈ ഇ-മെയിൽ വിലാസം ഇതിനകം രജിസ്റ്റർ ചെയ്തിട്ടുണ്ട്. ദയവായി ലോഗിൻ ചെയ്യുക (Email already in use).';
        case 'weak-password':
          return 'നൽകിയ പാസ്‌വേഡ് വളരെ ദുർബലമാണ്. കുറഞ്ഞത് 6 അക്ഷരങ്ങൾ നൽകുക (Weak password).';
        case 'invalid-email':
          return 'നൽകിയ ഇ-മെയിൽ വിലാസം സാധുതയുള്ളതല്ല (Invalid email format).';
        case 'operation-not-allowed':
          return 'ഇ-മെയിൽ രജിസ്ട്രേഷൻ ഫയർബേസിൽ എനേബിൾ ചെയ്തിട്ടില്ല (Email Auth not enabled).';
        case 'network-request-failed':
          return 'ഇന്റർനെറ്റ് കണക്ഷൻ ലഭ്യമല്ല (Network error).';
        case 'wrong-password':
        case 'invalid-credential':
        case 'INVALID_LOGIN_CREDENTIALS':
          return 'നൽകിയ പാസ്‌വേഡ് അല്ലെങ്കിൽ ഫോൺ/ഇമെയിൽ തെറ്റാണ്. പാസ്‌വേഡ് ഓർമ്മയില്ലെങ്കിൽ "Forgot Password / പാസ്‌വേഡ് മാറ്റുക" ഉപയോഗിക്കുക (Incorrect password or credentials).';
        case 'user-not-found':
          return 'ഈ അക്കൗണ്ട് കണ്ടെത്താനായില്ല. ദയവായി രജിസ്റ്റർ ചെയ്യുകയോ വിവരങ്ങൾ പരിശോധിക്കുകയോ ചെയ്യുക (User account not found).';
        case 'user-disabled':
          return 'ഈ അക്കൗണ്ട് താല്ക്കാലികമായി മരവിപ്പിച്ചിരിക്കുകയാണ്. അഡ്മിനുമായി ബന്ധപ്പെടുക (User account disabled).';
        case 'requires-recent-login':
          return 'സുരക്ഷ മുൻനിർത്തി ദയവായി വീണ്ടും ലോഗിൻ ചെയ്ത ശേഷം ശ്രമിക്കുക (Requires recent login).';
        case 'credential-already-in-use':
          return 'ഈ ക്രഡൻഷ്യൽ ഇതിനകം മറ്റൊരു അക്കൗണ്ടുമായി ലിങ്ക് ചെയ്തിട്ടുണ്ട് (Credential already in use).';
        default:
          return error.message ?? error.code;
      }
    }
    return str;
  }

  /// Verifies phone number and initiates Phone Auth OTP verification.
  /// Works across Android, iOS, and Web.
  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    Function(String verificationId, int? resendToken)? onCodeSent,
    Function(String verificationId)? codeSent,
    Function(dynamic error)? onError,
    Function(FirebaseAuthException e)? verificationFailed,
    Function(UserCredential credential)? onVerificationCompleted,
    int? resendToken,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final formattedPhone = formatE164(phoneNumber);
    if (formattedPhone.isEmpty || formattedPhone.length < 10) {
      const err = 'സാധുവായ 10 അക്ക ഫോൺ നമ്പർ നൽകുക.';
      onError?.call(err);
      return;
    }

    void notifyError(dynamic err) {
      debugPrint('FirebaseAuthService: Error: $err');
      if (onError != null) {
        onError(err);
      } else if (verificationFailed != null) {
        if (err is FirebaseAuthException) {
          verificationFailed(err);
        } else {
          verificationFailed(
            FirebaseAuthException(code: 'unknown', message: err.toString()),
          );
        }
      }
    }

    // 1. Web Implementation (Laptop / Browser)
    if (kIsWeb) {
      try {
        debugPrint('FirebaseAuthService: Requesting OTP on Web for $formattedPhone');
        ConfirmationResult confirmation;
        try {
          confirmation = await _auth.signInWithPhoneNumber(formattedPhone);
        } catch (e) {
          debugPrint('FirebaseAuthService: Default Web Phone Auth attempt notice: $e');
          final verifier = RecaptchaVerifier(
            auth: FirebaseAuthPlatform.instance,
            container: 'recaptcha-container',
            size: RecaptchaVerifierSize.compact,
            theme: RecaptchaVerifierTheme.light,
          );
          confirmation = await _auth.signInWithPhoneNumber(formattedPhone, verifier);
        }
        _webConfirmationResult = confirmation;
        _verificationId = confirmation.verificationId;
        debugPrint('FirebaseAuthService: Web OTP sent. Verification ID: $_verificationId');
        onCodeSent?.call(confirmation.verificationId, null);
        codeSent?.call(confirmation.verificationId);
      } catch (e) {
        debugPrint('FirebaseAuthService: Web Phone Auth error: $e');
        notifyError(e);
      }
      return;
    }

    // 2. Mobile Implementation (Android / iOS)
    try {
      final tokenToUse = resendToken ?? _resendToken;

      await _auth.verifyPhoneNumber(
        phoneNumber: formattedPhone,
        timeout: timeout,
        forceResendingToken: tokenToUse,
        verificationCompleted: (PhoneAuthCredential credential) async {
          debugPrint('FirebaseAuthService: Auto/Instant verification triggered');
          try {
            final userCredential = await _auth.signInWithCredential(credential);
            debugPrint(
              'FirebaseAuthService: Automatic sign-in completed for ${userCredential.user?.phoneNumber}',
            );
            if (onVerificationCompleted != null) {
              onVerificationCompleted(userCredential);
            }
          } catch (e) {
            debugPrint('FirebaseAuthService: Automatic sign-in error: $e');
            notifyError(e);
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          debugPrint(
            'FirebaseAuthService: Verification failed: ${e.code} - ${e.message}',
          );
          notifyError(e);
        },
        codeSent: (String verificationId, int? newResendToken) {
          _verificationId = verificationId;
          _resendToken = newResendToken;
          debugPrint(
            'FirebaseAuthService: OTP code sent. Verification ID: $verificationId, ResendToken: $newResendToken',
          );
          if (onCodeSent != null) {
            onCodeSent(verificationId, newResendToken);
          } else if (codeSent != null) {
            codeSent(verificationId);
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
          debugPrint('FirebaseAuthService: Auto retrieval timeout for $verificationId');
        },
      );
    } catch (e) {
      debugPrint('FirebaseAuthService: verifyPhoneNumber unexpected error: $e');
      notifyError(e);
    }
  }

  /// Verifies 6-digit SMS OTP and signs in the user
  Future<UserCredential?> verifyOTP({
    String? verificationId,
    required String smsCode,
    Function(dynamic error)? onError,
  }) async {
    final cleanCode = smsCode.trim();
    if (cleanCode.isEmpty) {
      debugPrint('FirebaseAuthService: SMS Code is empty.');
      onError?.call('SMS Code is empty');
      return null;
    }

    // Web confirmation
    if (kIsWeb && _webConfirmationResult != null) {
      try {
        final credential = await _webConfirmationResult!.confirm(cleanCode);
        debugPrint(
          'FirebaseAuthService: Web OTP verified successfully for ${credential.user?.phoneNumber}',
        );
        return credential;
      } catch (e) {
        debugPrint('FirebaseAuthService: Web OTP verification error: $e');
        onError?.call(e);
        return null;
      }
    }

    // Mobile PhoneAuthCredential confirmation
    final effectiveVerificationId = verificationId ?? _verificationId;
    if (effectiveVerificationId == null || effectiveVerificationId.isEmpty) {
      const err = 'Verification ID is null. Call verifyPhoneNumber first.';
      debugPrint('FirebaseAuthService: $err');
      onError?.call(err);
      return null;
    }

    try {
      final PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: effectiveVerificationId.trim(),
        smsCode: cleanCode,
      );
      final userCredential = await _auth.signInWithCredential(credential);
      debugPrint(
        'FirebaseAuthService: User verified successfully: ${userCredential.user?.phoneNumber}',
      );
      return userCredential;
    } on FirebaseAuthException catch (e) {
      debugPrint(
        'FirebaseAuthService: OTP verification FirebaseAuthException: ${e.code} - ${e.message}',
      );
      onError?.call(e);
      return null;
    } catch (e) {
      debugPrint('FirebaseAuthService: OTP verification unexpected error: $e');
      onError?.call(e);
      return null;
    }
  }

  /// Backward-compatibility alias for `verifyOTP`
  Future<UserCredential?> signInWithOTP(String smsCode) =>
      verifyOTP(smsCode: smsCode);

  /// Creates a new Firebase Auth account with Email and Password
  Future<UserCredential?> createUserWithEmailAndPassword({
    required String email,
    required String password,
    Function(dynamic error)? onError,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );
      debugPrint(
        'FirebaseAuthService: User created successfully: ${credential.user?.uid}',
      );
      return credential;
    } on FirebaseAuthException catch (e) {
      debugPrint(
        'FirebaseAuthService: createUser FirebaseAuthException: ${e.code} - ${e.message}',
      );
      onError?.call(e);
      return null;
    } catch (e) {
      debugPrint('FirebaseAuthService: createUser unexpected error: $e');
      onError?.call(e);
      return null;
    }
  }

  /// Direct sign in with email and password
  Future<UserCredential?> signInWithEmailAndPassword({
    required String email,
    required String password,
    Function(dynamic error)? onError,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );
      debugPrint('FirebaseAuthService: User signed in successfully: ${credential.user?.uid}');
      return credential;
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuthService: signInWithEmailAndPassword error: ${e.code} - ${e.message}');
      onError?.call(e);
      return null;
    } catch (e) {
      debugPrint('FirebaseAuthService: signInWithEmailAndPassword unexpected error: $e');
      onError?.call(e);
      return null;
    }
  }

  /// Robust multi-strategy sign-in that accepts email OR phone number and password.
  /// Resolves candidate emails (real registered email in Firestore, synthetic emails with and without +91),
  /// attempts authentication across candidates, and self-heals if the Firestore user document password matches.
  Future<UserCredential?> signInWithEmailOrPhoneAndPassword({
    required String emailOrPhone,
    required String password,
    Function(dynamic error)? onError,
  }) async {
    final input = emailOrPhone.trim();
    final cleanPass = password.trim();

    if (input.isEmpty || cleanPass.isEmpty) {
      const err = 'ദയവായി ഫോൺ/ഇമെയിലും പാസ്‌വേഡും നൽകുക.';
      onError?.call(err);
      return null;
    }

    final List<String> candidateEmails = [];
    String? matchedStoredPassword;
    String? matchedUserId;

    if (input.contains('@')) {
      final cleanInputEmail = input.trim().toLowerCase();
      candidateEmails.add(cleanInputEmail);
      // Query Firestore to see if this user has an associated phone number with synthetic accounts
      try {
        final collections = ['users', 'kurichiyar_profiles', 'ft_members', 'agents'];
        for (final col in collections) {
          final snap = await FirebaseFirestore.instance
              .collection(col)
              .where('email', isEqualTo: cleanInputEmail)
              .limit(1)
              .get();
          if (snap.docs.isNotEmpty) {
            final data = snap.docs.first.data();
            matchedStoredPassword = data['password']?.toString();
            matchedUserId = snap.docs.first.id;
            final p = data['phone'] ?? data['phone_number'] ?? data['phoneNumber'] ?? data['mobile'];
            if (p != null) {
              final last10 = formatE164(p.toString()).replaceAll('+91', '');
              if (last10.length == 10) {
                final s1 = '+91$last10@auth.kurichiyar.com';
                final s2 = '$last10@auth.kurichiyar.com';
                if (!candidateEmails.contains(s1)) candidateEmails.add(s1);
                if (!candidateEmails.contains(s2)) candidateEmails.add(s2);
              }
            }
            break;
          }
        }
      } catch (e) {
        debugPrint('FirebaseAuthService: Firestore lookup for email failed: $e');
      }
    } else {
      // Input is a phone number
      final cleanDigits = input.replaceAll(RegExp(r'\D'), '');
      String last10 = cleanDigits;
      if (cleanDigits.length > 10) {
        last10 = cleanDigits.substring(cleanDigits.length - 10);
      }

      final phoneVariants = [
        last10,
        '+91$last10',
        '91$last10',
        '0$last10',
        input,
      ];

      // Query Firestore collections by phone to discover real registered email
      try {
        final collections = ['users', 'kurichiyar_profiles', 'ft_members', 'agents'];
        final phoneFields = ['phone', 'phoneNumber', 'phone_number', 'mobile', 'wife_phone'];
        for (final col in collections) {
          for (final field in phoneFields) {
            for (final pv in phoneVariants) {
              final snap = await FirebaseFirestore.instance
                  .collection(col)
                  .where(field, isEqualTo: pv)
                  .limit(1)
                  .get();
              if (snap.docs.isNotEmpty) {
                final data = snap.docs.first.data();
                matchedStoredPassword ??= data['password']?.toString();
                matchedUserId ??= snap.docs.first.id;
                final regEmail = data['email']?.toString();
                if (regEmail != null && regEmail.contains('@') && !candidateEmails.contains(regEmail.toLowerCase())) {
                  candidateEmails.add(regEmail.toLowerCase());
                }
                break;
              }
            }
            if (candidateEmails.isNotEmpty) break;
          }
        }
      } catch (e) {
        debugPrint('FirebaseAuthService: Firestore lookup for phone failed: $e');
      }

      // Add synthetic email candidates
      if (last10.length == 10) {
        final s1 = '+91$last10@auth.kurichiyar.com';
        final s2 = '$last10@auth.kurichiyar.com';
        final s3 = '+91$last10@kurichiyar.com';
        final s4 = '$last10@kurichiyar.com';
        if (!candidateEmails.contains(s1)) candidateEmails.add(s1);
        if (!candidateEmails.contains(s2)) candidateEmails.add(s2);
        if (!candidateEmails.contains(s3)) candidateEmails.add(s3);
        if (!candidateEmails.contains(s4)) candidateEmails.add(s4);
      } else if (cleanDigits.isNotEmpty) {
        final s = '$cleanDigits@auth.kurichiyar.com';
        if (!candidateEmails.contains(s)) candidateEmails.add(s);
      }
    }

    debugPrint('FirebaseAuthService: Candidate login emails to test: $candidateEmails');

    FirebaseAuthException? lastAuthException;
    dynamic lastGenericError;

    for (final email in candidateEmails) {
      try {
        debugPrint('FirebaseAuthService: Trying sign-in with $email');
        final credential = await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        debugPrint('FirebaseAuthService: Sign-in SUCCESS with $email for UID: ${credential.user?.uid}');
        return credential;
      } on FirebaseAuthException catch (e) {
        debugPrint('FirebaseAuthService: Sign-in failed with $email: [${e.code}] ${e.message}');
        lastAuthException = e;
        if (e.code == 'user-not-found') {
          continue;
        } else if (e.code == 'wrong-password' ||
            e.code == 'invalid-credential' ||
            e.code == 'INVALID_LOGIN_CREDENTIALS') {
          // Try with cleanPass as fallback
          try {
            final cred2 = await _auth.signInWithEmailAndPassword(
              email: email,
              password: cleanPass,
            );
            return cred2;
          } catch (_) {}
          continue;
        } else {
          break;
        }
      } catch (e) {
        debugPrint('FirebaseAuthService: Unexpected error with $email: $e');
        lastGenericError = e;
        break;
      }
    }

    // Auto-healing fallback: If Firebase Auth couldn't authenticate, but Firestore doc matches entered password
    if (matchedStoredPassword != null &&
        (matchedStoredPassword == password || matchedStoredPassword == cleanPass) &&
        candidateEmails.isNotEmpty) {
      debugPrint('FirebaseAuthService: Stored password matches! Auto-healing Firebase Auth credential...');
      try {
        final primaryEmail = candidateEmails.first;
        final newCred = await _auth.createUserWithEmailAndPassword(
          email: primaryEmail,
          password: password,
        );
        debugPrint('FirebaseAuthService: Auto-created Firebase Auth user with $primaryEmail');
        return newCred;
      } catch (e) {
        debugPrint('FirebaseAuthService: Auto-heal creation error: $e');
      }
    }

    final finalError = lastAuthException ?? lastGenericError ?? 'Invalid credentials';
    onError?.call(finalError);
    return null;
  }

  /// Sends a Firebase password reset email to the user's registered email address.
  /// If phone number is passed, looks up registered email in Firestore.
  Future<bool> sendPasswordResetEmail({
    required String emailOrPhone,
    ActionCodeSettings? actionCodeSettings,
    Function(String successMessage)? onSuccess,
    Function(dynamic error)? onError,
  }) async {
    final input = emailOrPhone.trim();
    if (input.isEmpty) {
      const err = 'ദയവായി ഇമെയിൽ അല്ലെങ്കിൽ ഫോൺ നമ്പർ നൽകുക.';
      onError?.call(err);
      return false;
    }

    String? targetEmail;
    if (input.contains('@')) {
      targetEmail = input;
    } else {
      final cleanDigits = input.replaceAll(RegExp(r'\D'), '');
      String last10 = cleanDigits.length >= 10 ? cleanDigits.substring(cleanDigits.length - 10) : cleanDigits;
      final phoneVariants = [last10, '+91$last10', '91$last10', '0$last10', input];

      try {
        final collections = ['users', 'kurichiyar_profiles', 'ft_members', 'agents'];
        final phoneFields = ['phone', 'phoneNumber', 'phone_number', 'mobile'];
        for (final col in collections) {
          for (final field in phoneFields) {
            for (final pv in phoneVariants) {
              final snap = await FirebaseFirestore.instance
                  .collection(col)
                  .where(field, isEqualTo: pv)
                  .limit(1)
                  .get();
              if (snap.docs.isNotEmpty) {
                final e = snap.docs.first.data()['email']?.toString();
                if (e != null && e.contains('@') && !e.contains('@auth.kurichiyar.com')) {
                  targetEmail = e;
                  break;
                }
              }
            }
            if (targetEmail != null) break;
          }
          if (targetEmail != null) break;
        }
      } catch (e) {
        debugPrint('FirebaseAuthService: Firestore lookup for reset email failed: $e');
      }
    }

    if (targetEmail == null || targetEmail.isEmpty || targetEmail.contains('@auth.kurichiyar.com')) {
      const err = 'ഈ ഫോൺ നമ്പറുമായി രജിസ്റ്റർ ചെയ്ത ഇമെയിൽ കണ്ടെത്താനായില്ല. ദയവായി "SMS വഴി പാസ്‌വേഡ് മാറ്റുക (Phone SMS OTP)" ഉപയോഗിക്കുക.';
      onError?.call(err);
      return false;
    }

    try {
      if (actionCodeSettings != null) {
        await _auth.sendPasswordResetEmail(email: targetEmail, actionCodeSettings: actionCodeSettings);
      } else {
        await _auth.sendPasswordResetEmail(email: targetEmail);
      }
      final msg = '$targetEmail എന്ന ഇമെയിലിലേക്ക് പാസ്‌വേഡ് മാറ്റാനുള്ള ലിങ്ക് അയച്ചിട്ടുണ്ട്. ദയവായി നിങ്ങളുടെ ഇൻബോക്സ്/സ്പാം ഫോൾഡർ പരിശോധിക്കുക.';
      debugPrint('FirebaseAuthService: Password reset email sent to $targetEmail');
      onSuccess?.call(msg);
      return true;
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuthService: sendPasswordResetEmail FirebaseAuthException: ${e.code} - ${e.message}');
      onError?.call(e);
      return false;
    } catch (e) {
      debugPrint('FirebaseAuthService: sendPasswordResetEmail unexpected error: $e');
      onError?.call(e);
      return false;
    }
  }

  /// Displays a modal sheet to easily guide users through Forgot / Reset Password
  static void showPasswordResetOptions(BuildContext context, {String? initialInput}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final emailPhoneController = TextEditingController(text: initialInput ?? '');
        bool isSubmitting = false;

        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF000080).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.lock_reset_rounded,
                          color: Color(0xFF000080),
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'പാസ്‌വേഡ് റീസെറ്റ് ചെയ്യുക (Reset Password)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'പാസ്‌വേഡ് മാറ്റാൻ താഴെ പറയുന്നതിൽ സൗകര്യപ്രദമായ ഒരു വഴി തിരഞ്ഞെടുക്കുക:',
                    style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 18),

                  // Option 1: Phone SMS OTP
                  Material(
                    color: const Color(0xFFF8FAFC),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.grey.shade200),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFF000080),
                        foregroundColor: Colors.white,
                        child: Icon(Icons.sms_rounded, size: 20),
                      ),
                      title: const Text(
                        'SMS OTP വഴി പാസ്‌വേഡ് മാറ്റുക',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      subtitle: const Text(
                        'രജിസ്റ്റർ ചെയ്ത മൊബൈൽ നമ്പറിലേക്ക് SMS OTP വഴി മാറ്റാം',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ForgotPasswordScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Option 2: Email reset link
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Row(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: Color(0xFF16A34A),
                              foregroundColor: Colors.white,
                              child: Icon(Icons.email_outlined, size: 18),
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'ഇമെയിൽ വഴി റീസെറ്റ് ലിങ്ക് അയക്കുക',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: emailPhoneController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            hintText: 'ഇമെയിൽ അല്ലെങ്കിൽ ഫോൺ നമ്പർ നൽകുക',
                            hintStyle: const TextStyle(fontSize: 12),
                            prefixIcon: const Icon(Icons.alternate_email_rounded, size: 20),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  final val = emailPhoneController.text.trim();
                                  if (val.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('ദയവായി ഇമെയിൽ അല്ലെങ്കിൽ ഫോൺ നൽകുക')),
                                    );
                                    return;
                                  }
                                  setModalState(() => isSubmitting = true);
                                  await FirebaseAuthService.instance.sendPasswordResetEmail(
                                    emailOrPhone: val,
                                    onSuccess: (msg) {
                                      Navigator.pop(ctx);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(msg), backgroundColor: Colors.green),
                                      );
                                    },
                                    onError: (err) {
                                      setModalState(() => isSubmitting = false);
                                      final readable = FirebaseAuthService.getReadableErrorMessage(err);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(readable), backgroundColor: Colors.red),
                                      );
                                    },
                                  );
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Text('റീസെറ്റ് ലിങ്ക് അയക്കുക (Send Link)'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Sends a Firebase email verification link to the user's email address
  Future<bool> sendEmailVerification({
    User? userOverride,
    ActionCodeSettings? actionCodeSettings,
    Function(dynamic error)? onError,
  }) async {
    try {
      final user = userOverride ?? _auth.currentUser;
      if (user != null && !user.emailVerified) {
        if (actionCodeSettings != null) {
          await user.sendEmailVerification(actionCodeSettings);
        } else {
          await user.sendEmailVerification();
        }
        debugPrint(
          'FirebaseAuthService: Verification email sent to ${user.email}',
        );
        return true;
      }
      return false;
    } on FirebaseAuthException catch (e) {
      debugPrint(
        'FirebaseAuthService: sendEmailVerification FirebaseAuthException: ${e.code} - ${e.message}',
      );
      onError?.call(e);
      return false;
    } catch (e) {
      debugPrint('FirebaseAuthService: sendEmailVerification unexpected error: $e');
      onError?.call(e);
      return false;
    }
  }

  /// Reloads user data and checks if email is verified
  Future<bool> checkEmailVerified({User? userOverride}) async {
    try {
      final user = userOverride ?? _auth.currentUser;
      if (user != null) {
        await user.reload();
        return _auth.currentUser?.emailVerified ?? false;
      }
      return false;
    } catch (e) {
      debugPrint('FirebaseAuthService: checkEmailVerified error: $e');
      return false;
    }
  }

  /// Signs out of Firebase Auth
  Future<void> signOut() async {
    await _auth.signOut();
    MainScreenAccessGuard.clearApprovedEmailUids();
  }

  /// Current logged-in Firebase user
  User? get currentUser => _auth.currentUser;

  /// Normalizes and returns a valid Firebase UID string.
  /// Falls back to the current authenticated user's UID if input is empty.
  static String toValidFirebaseUid(String? userId) {
    if (userId != null && userId.trim().isNotEmpty) {
      return userId.trim().replaceAll('/', '_');
    }
    return FirebaseAuth.instance.currentUser?.uid ?? '';
  }
}
