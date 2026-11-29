import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

int _firebaseErrorLogCount = 0;
final Set<String> _loggedErrorSignatures = {};

/// Configures crash boundaries and throttled Firestore error logging.
void configureGlobalErrorHandlers() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    _logErrorToFirebase(details.exceptionAsString());
  };

  PlatformDispatcher.instance.onError = (error, _) {
    _logErrorToFirebase(error.toString());
    return true;
  };

  ErrorWidget.builder = (details) => Material(
        color: Colors.transparent,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Render error caught safely:\n${details.exceptionAsString()}',
              style: const TextStyle(color: Colors.red, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
}

Future<void> _logErrorToFirebase(String message) async {
  if (_firebaseErrorLogCount >= 3) return;
  final sig = message.length > 50 ? message.substring(0, 50) : message;
  if (!_loggedErrorSignatures.add(sig)) return;
  _firebaseErrorLogCount++;
  try {
    final user = FirebaseAuth.instance.currentUser?.email ??
        FirebaseAuth.instance.currentUser?.uid ??
        'Guest';
    await FirebaseFirestore.instance.collection('app_error_logs').add({
      'error_message': message,
      'user_affected': user,
      'created_at': FieldValue.serverTimestamp(),
    });
  } catch (_) {}
}
