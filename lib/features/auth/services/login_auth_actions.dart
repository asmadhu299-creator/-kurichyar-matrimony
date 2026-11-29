import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/services/auth_service.dart';

/// Handles Google Authentication for LoginPage with clean error handling.
class LoginAuthActions {
  static Future<UserCredential?> performGoogleAuth(BuildContext context) async {
    try {
      final cred = await AuthService.instance.signInWithGoogle();
      return cred;
    } catch (e) {
      await FirebaseAuth.instance.signOut();
      try {
        await GoogleSignIn().signOut();
      } catch (_) {}
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Google Sign-In Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return null;
    }
  }
}
