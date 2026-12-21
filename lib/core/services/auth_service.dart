import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'consent_service.dart';
import 'firebase_auth_service.dart';
import 'main_screen_access_guard.dart';

class AuthService {
  static final AuthService instance = AuthService._internal();
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId: kIsWeb
        ? '224732363568-2esu3ndodmul0j33u4fub8cpfsj263k6.apps.googleusercontent.com'
        : null,
    scopes: ['email', 'profile'],
  );

  /// നിലവിലെ ലോഗിൻ ചെയ്ത യൂസർ
  User? get currentUser => _auth.currentUser;

  /// Email and Password based sign up
  Future<UserCredential> signUpWithEmailPassword(
    String email,
    String password,
  ) async {
    debugPrint('Signing up using email: $email');
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    if (credential.user != null) {
      await _injectConsentMetadata(credential.user!.uid);
    }
    return credential;
  }

  /// Email and Password based sign in
  Future<UserCredential> signInWithEmailPassword(
    String email,
    String password,
  ) async {
    debugPrint('Signing in using email: $email');
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    if (credential.user != null) {
      await _injectConsentMetadata(credential.user!.uid);
    }
    return credential;
  }

  /// 100% Free Authentication: Phone + Password mapped to a synthetic email.
  /// Bypasses SMS OTP gateways entirely.
  Future<UserCredential> signUpWithPhonePassword(
    String countryCode,
    String phone,
    String password,
  ) async {
    final syntheticEmail = '$countryCode$phone@auth.kurichiyar.com';
    debugPrint('Signing up using synthetic email: $syntheticEmail');

    final credential = await _auth.createUserWithEmailAndPassword(
      email: syntheticEmail,
      password: password,
    );

    if (credential.user != null) {
      // ഫോൺ നമ്പർ ഫയർസ്റ്റോറിലെ പ്രൊഫൈലിലേക്ക് സേവ് ചെയ്യുന്നു
      await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(credential.user!.uid)
          .set({
        'phone_number': '$countryCode$phone',
        'email': '', // Keep empty until user enters real email
        'created_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await _injectConsentMetadata(credential.user!.uid);
    }
    return credential;
  }

  Future<UserCredential> signInWithPhonePassword(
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
  }

  /// Google Sign-In (Firebase Authentication)
  /// Supports Flutter Web with signInWithPopup, automatic fallback to signInWithRedirect,
  /// and graceful handling of popup-closed-by-user.
  Future<UserCredential?> signInWithGoogle({bool useRedirectOnWeb = false}) async {
    // 1. Web Implementation
    if (kIsWeb) {
      final GoogleAuthProvider googleProvider = GoogleAuthProvider();
      googleProvider.addScope('email');
      googleProvider.addScope('profile');
      googleProvider.setCustomParameters({'prompt': 'select_account'});

      if (useRedirectOnWeb) {
        debugPrint('[AuthService Web] Initiating signInWithRedirect...');
        await _auth.signInWithRedirect(googleProvider);
        return null;
      }

      try {
        debugPrint('[AuthService Web] Initiating signInWithPopup...');
        final userCredential = await _auth.signInWithPopup(googleProvider);
        if (userCredential.user != null) {
          await _injectConsentMetadata(userCredential.user!.uid);
        }
        return userCredential;
      } on FirebaseAuthException catch (e) {
        debugPrint('[AuthService Web] FirebaseAuthException: ${e.code} - ${e.message}');
        if (e.code == 'popup-blocked' ||
            e.code == 'web-storage-unsupported' ||
            e.code.contains('cross-origin') ||
            e.code.contains('coop')) {
          debugPrint('[AuthService Web] Popup blocked or COOP policy, falling back to signInWithRedirect...');
          try {
            await _auth.signInWithRedirect(googleProvider);
          } catch (_) {}
          return null;
        }
        if (e.code == 'popup-closed-by-user' ||
            e.code == 'cancelled-popup-request') {
          debugPrint('[AuthService Web] Popup closed by user.');
          return null;
        }
        rethrow;
      } catch (e) {
        final str = e.toString().toLowerCase();
        if (str.contains('cross-origin') ||
            str.contains('coop') ||
            str.contains('window.closed') ||
            str.contains('opener') ||
            str.contains('popup_blocked')) {
          debugPrint('[AuthService Web] COOP / Popup error caught. Falling back to signInWithRedirect: $e');
          try {
            await _auth.signInWithRedirect(googleProvider);
          } catch (_) {}
          return null;
        }
        if (str.contains('popup_closed') ||
            str.contains('popup-closed') ||
            str.contains('canceled') ||
            str.contains('cancelled') ||
            str.contains('sign_in_canceled')) {
          debugPrint('[AuthService Web] Sign-in cancelled/closed: $e');
          return null;
        }
        rethrow;
      }
    }

    // 2. Mobile Implementation (Android / iOS)
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        debugPrint('[AuthService Mobile] Google Sign-In canceled by user.');
        return null;
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);

      if (userCredential.user != null) {
        await _injectConsentMetadata(userCredential.user!.uid);
      }

      debugPrint('Successfully signed in with Google: ${googleUser.email}');
      return userCredential;
    } catch (e) {
      final str = e.toString().toLowerCase();
      if (str.contains('sign_in_canceled') ||
          str.contains('canceled') ||
          str.contains('cancelled') ||
          str.contains('popup_closed')) {
        debugPrint('[AuthService Mobile] Google Sign-In canceled by user.');
        return null;
      }
      debugPrint('Google Sign-In Error: $e');
      rethrow;
    }
  }

  /// Securely updates admin credentials in Firebase Auth and Firestore profile.
  Future<void> updateAdminCredentials(
    String newEmail,
    String newPassword,
  ) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('No active admin session found.');
    }

    if (newEmail.isNotEmpty) {
      await user.verifyBeforeUpdateEmail(newEmail);
      await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(user.uid)
          .set({'email': newEmail}, SetOptions(merge: true));
    }

    if (newPassword.isNotEmpty) {
      await user.updatePassword(newPassword);
    }
  }

  /// Sign out from Google and Firebase
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
    MainScreenAccessGuard.clearApprovedEmailUids();
  }

  Future<void> _injectConsentMetadata(String uid) async {
    try {
      final consentData = await ConsentService.getConsentMetadata();
      if (consentData != null) {
        await ConsentService.uploadConsent(uid, consentData);
        debugPrint('Injected consent metadata for user $uid');
      }
    } catch (e) {
      debugPrint('Failed to inject consent metadata: $e');
    }
  }
}
