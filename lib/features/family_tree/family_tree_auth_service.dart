import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/services/feature_toggle_service.dart';
import 'package:kurichiyar_matrimony/core/services/main_screen_access_guard.dart';
import 'family_tree_home_screen.dart';
import 'family_registration_screen.dart';

/// Service responsible for Google Authentication and routing for the Family Tree module.
class FamilyTreeAuthService {
  static const String _webClientId =
      '224732363568-2esu3ndodmul0j33u4fub8cpfsj263k6.apps.googleusercontent.com';

  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId: kIsWeb ? _webClientId : null,
    scopes: ['email', 'profile'],
  );

  /// Trigger Google Sign-In and authenticate with Firebase.
  /// On Flutter Web: Uses FirebaseAuth's signInWithPopup with automatic fallback to signInWithRedirect.
  /// Gracefully catches and handles 'popup-closed-by-user' and cancellation errors.
  static Future<UserCredential?> signInWithGoogle({
    bool forceRedirectOnWeb = false,
  }) async {
    // 1. Web Implementation
    if (kIsWeb) {
      final GoogleAuthProvider googleProvider = GoogleAuthProvider();
      googleProvider.addScope('email');
      googleProvider.addScope('profile');
      googleProvider.setCustomParameters({'prompt': 'select_account'});

      if (forceRedirectOnWeb) {
        debugPrint('[GoogleSignIn Web] Initiating signInWithRedirect...');
        await FirebaseAuth.instance.signInWithRedirect(googleProvider);
        return null;
      }

      try {
        debugPrint('[GoogleSignIn Web] Initiating signInWithPopup...');
        return await FirebaseAuth.instance.signInWithPopup(googleProvider);
      } on FirebaseAuthException catch (e) {
        debugPrint('[GoogleSignIn Web] FirebaseAuthException: ${e.code} - ${e.message}');
        if (e.code == 'popup-closed-by-user' ||
            e.code == 'cancelled-popup-request') {
          debugPrint('[GoogleSignIn Web] Popup was closed by the user.');
          return null;
        }
        if (e.code == 'popup-blocked' || e.code == 'web-storage-unsupported') {
          debugPrint('[GoogleSignIn Web] Popup blocked by browser. Falling back to signInWithRedirect...');
          await FirebaseAuth.instance.signInWithRedirect(googleProvider);
          return null;
        }
        rethrow;
      } catch (e) {
        final str = e.toString().toLowerCase();
        if (str.contains('popup_closed') ||
            str.contains('popup-closed') ||
            str.contains('cancelled') ||
            str.contains('canceled') ||
            str.contains('sign_in_canceled')) {
          debugPrint('[GoogleSignIn Web] Sign-in cancelled/closed: $e');
          return null;
        }
        rethrow;
      }
    }

    // 2. Mobile Implementation (Android / iOS)
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        // User cancelled the Google sign-in dialog
        debugPrint('[GoogleSignIn Mobile] User cancelled Google sign-in dialog.');
        return null;
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      return await FirebaseAuth.instance.signInWithCredential(credential);
    } catch (e) {
      final str = e.toString().toLowerCase();
      if (str.contains('sign_in_canceled') ||
          str.contains('canceled') ||
          str.contains('cancelled') ||
          str.contains('popup_closed')) {
        debugPrint('[GoogleSignIn Mobile] Sign-in cancelled by user.');
        return null;
      }
      debugPrint('[GoogleSignIn Mobile] Error: $e');
      rethrow;
    }
  }

  /// Checks for pending redirect results on Web (when signInWithRedirect was used)
  static Future<UserCredential?> checkRedirectResult() async {
    if (!kIsWeb) return null;
    try {
      return await FirebaseAuth.instance.getRedirectResult();
    } catch (e) {
      debugPrint('[GoogleSignIn Web] Error checking redirect result: $e');
      return null;
    }
  }

  /// Full Family Tree flow on tapping "Continue with Google":
  /// 1. Authenticate with Google & Firebase
  /// 2. Check Firestore collection `ft_members` for the user's UID
  /// 3. If document exists: pushReplacement to FamilyTreeHomeScreen(memberData: doc.data())
  /// 4. If document does NOT exist: pushReplacement to FamilyRegistrationScreen pre-filling name, email, photo URL
  static Future<void> handleContinueWithGoogle(
    BuildContext context, {
    bool useRedirectOnWeb = false,
  }) async {
    bool isDialogShowing = false;

    void showLoading(String message) {
      isDialogShowing = true;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => PopScope(
          canPop: false,
          child: Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 16,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(
                    color: Color(0xFF000080),
                    strokeWidth: 3,
                  ),
                  const SizedBox(width: 18),
                  Flexible(
                    child: Text(
                      message,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    void dismissLoading() {
      if (isDialogShowing && context.mounted) {
        isDialogShowing = false;
        Navigator.of(context, rootNavigator: true).pop();
      }
    }

    try {
      showLoading('Google വഴി ലോഗിൻ ചെയ്യുന്നു...');
      final userCredential = await signInWithGoogle(forceRedirectOnWeb: useRedirectOnWeb);
      dismissLoading();

      if (userCredential == null || userCredential.user == null) {
        // If redirect was initiated on web, wait for page to reload
        if (kIsWeb && useRedirectOnWeb) return;

        // User dismissed/closed the Google sign-in window
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.white, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Google സൈൻ-ഇൻ റദ്ദാക്കി (Sign-in was cancelled).',
                      style: TextStyle(color: Colors.white, fontSize: 13.5),
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF475569),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              margin: const EdgeInsets.all(16),
              duration: const Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      final user = userCredential.user!;
      final uid = user.uid;

      if (!FeatureToggleService.instance.isFamilyTreeEnabled) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('കുടുംബമാല ഫീച്ചർ താൽക്കാലികമായി അപ്‌ഡേറ്റ് ചെയ്യുകയാണ് (Under Maintenance). ഉടൻ ലഭ്യമാകും.'),
              backgroundColor: Color(0xFF1E293B),
            ),
          );
          await MainScreenAccessGuard.navigateIfAllowed(context, replace: true);
        }
        return;
      }

      try {
        showLoading('കുടുംബാംഗത്വം പരിശോധിക്കുന്നു...');
        final doc = await FirebaseFirestore.instance
            .collection('ft_members')
            .doc(uid)
            .get()
            .timeout(const Duration(seconds: 8));

        if (doc.exists && doc.data() != null) {
          final memberData = doc.data() as Map<String, dynamic>;
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('ft_is_registered', true);
            await prefs.setString('ft_member_uid', uid);
            await prefs.setString('ft_member_data', jsonEncode(memberData));
          } catch (_) {}

          dismissLoading();
          if (!context.mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => FamilyTreeHomeScreen(memberData: memberData),
            ),
          );
          return;
        }

        bool isRegisteredInUsers = false;
        try {
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .get()
              .timeout(const Duration(seconds: 5));
          if (userDoc.exists) {
            final data = userDoc.data() ?? {};
            if (data['category'] == 'family_tree' ||
                data['role'] == 'family_tree' ||
                data['ft_registered'] == true) {
              isRegisteredInUsers = true;
            }
          }
        } catch (_) {}

        dismissLoading();

        if (isRegisteredInUsers) {
          if (!context.mounted) return;
          Navigator.pushNamedAndRemoveUntil(
              context, '/family_tree', (route) => false);
          return;
        }

        await FirebaseAuth.instance.signOut();
        try {
          await _googleSignIn.signOut();
        } catch (_) {}

        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'നിങ്ങൾ ഇതിൽ രജിസ്റ്റർ ചെയ്തിട്ടില്ല. ദയവായി ആദ്യം രജിസ്റ്റർ ചെയ്യൂ! രജിസ്റ്റർ ചെയ്യാതെ ഗൂഗിൾ വഴി പ്രവേശിക്കാൻ കഴിയില്ല.',
            ),
            backgroundColor: Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 4),
          ),
        );

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => const FamilyRegistrationScreen(initialTabIndex: 0),
          ),
        );
      } finally {
        dismissLoading();
      }
    } catch (e) {
      dismissLoading();
      debugPrint('Google Sign-In entry exception: $e');

      final str = e.toString().toLowerCase();
      final isCancelled = str.contains('popup-closed-by-user') ||
          str.contains('popup_closed') ||
          str.contains('cancelled-popup-request') ||
          str.contains('sign_in_canceled') ||
          str.contains('canceled') ||
          str.contains('cancelled');

      if (context.mounted) {
        if (isCancelled) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.white, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Google സൈൻ-ഇൻ വിൻഡോ ക്ലോസ് ചെയ്തു (Sign-in cancelled).',
                      style: TextStyle(color: Colors.white, fontSize: 13.5),
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF475569),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              margin: const EdgeInsets.all(16),
              duration: const Duration(seconds: 3),
            ),
          );
        } else {
          String userFriendlyMsg = 'Google Sign-In താൽക്കാലികമായി പരാജയപ്പെട്ടു.';
          if (str.contains('popup-blocked') || str.contains('popup_blocked')) {
            userFriendlyMsg = 'ബ്രൗസറിൽ പോപ്പ്-അപ്പ് തടഞ്ഞിരിക്കുന്നു. ദയവായി പോപ്പ്-അപ്പ് അനുവദിക്കുക.';
          } else if (str.contains('network') || str.contains('connection')) {
            userFriendlyMsg = 'ഇന്റർനെറ്റ് കണക്ഷൻ പരിശോധിക്കുക (Network error).';
          }

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$userFriendlyMsg\n${e.toString().split('\n').first}'),
              backgroundColor: const Color(0xFFDC2626),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              margin: const EdgeInsets.all(16),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }
  }
}

/// Official Styled "Continue with Google" Button
class GoogleSignInButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String label;

  const GoogleSignInButton({
    super.key,
    this.onPressed,
    this.label = 'Continue with Google',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 320),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF3C4043),
          elevation: 2,
          shadowColor: Colors.black.withValues(alpha: 0.15),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300, width: 1.2),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Google 'G' stylized badge
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'G',
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontWeight: FontWeight.w900,
                  fontSize: 19,
                  color: Color(0xFF4285F4),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF3C4043),
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
