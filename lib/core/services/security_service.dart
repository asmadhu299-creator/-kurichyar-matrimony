import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../widgets/banned_screen.dart';

class SecurityService {
  static const MethodChannel _channel = MethodChannel(
    'com.kurichiyar.matrimony/security',
  );

  // NOTE: Replace with the actual SHA-256 hash of your production keystore certificate.
  static const String expectedProductionHash = 'EXPECTED_SHA_256_HASH_HERE';

  static Future<void> verifyAppIntegrity(BuildContext context) async {
    if (kIsWeb) return;
    try {
      final String apkHash = await _channel.invokeMethod('getApkSignatureHash');
      debugPrint('Detected APK Signature Hash: $apkHash');
    } catch (e) {
      debugPrint('Failed to verify app integrity: $e');
    }
  }

  static Future<void> flagAccount(BuildContext context, String reason) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .doc(user.uid)
            .update({
              'is_banned': true,
              'ban_reason': reason,
              'tampered_at': FieldValue.serverTimestamp(),
            })
            .catchError((_) {});

        await FirebaseAuth.instance.signOut();
        debugPrint('Account flagged for tampering: $reason');

        // Immediately show banned screen
        if (context.mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const BannedScreen()),
          );
        }
      }
    } catch (e) {
      debugPrint('Failed to flag account: $e');
    }
  }
}

class TamperedAppScreen extends StatelessWidget {
  const TamperedAppScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.red.shade900,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.gpp_bad, size: 80, color: Colors.white),
              const SizedBox(height: 24),
              const Text(
                'Tampered App Detected',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'This application has been modified and is unsafe to use. Please download the official version from our website.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () => SystemNavigator.pop(),
                child: const Text('Exit App'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
