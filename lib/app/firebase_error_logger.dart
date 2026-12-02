import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

int _firebaseErrorLogCount = 0;
final Set<String> _loggedErrorSignatures = {};

Future<void> logErrorToFirebase(String errorMessage) async {
  if (_firebaseErrorLogCount >= 3) return;
  final signature =
      errorMessage.length > 50 ? errorMessage.substring(0, 50) : errorMessage;
  if (_loggedErrorSignatures.contains(signature)) return;
  _loggedErrorSignatures.add(signature);
  _firebaseErrorLogCount++;

  try {
    final user = FirebaseAuth.instance.currentUser?.email ??
        FirebaseAuth.instance.currentUser?.uid ??
        'Guest';
    await FirebaseFirestore.instance.collection('app_error_logs').add({
      'error_message': errorMessage,
      'user_affected': user,
      'created_at': FieldValue.serverTimestamp(),
    });
  } catch (_) {}
}

void configureGlobalErrorHandlers() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('[FlutterError Caught]: ${details.exceptionAsString()}');
    logErrorToFirebase(details.exceptionAsString());
  };
  PlatformDispatcher.instance.onError = (error, _) {
    debugPrint('[PlatformDispatcher Error Caught]: $error');
    logErrorToFirebase(error.toString());
    return true;
  };
  ErrorWidget.builder = (details) {
    debugPrint('[ErrorWidget Caught]: ${details.exceptionAsString()}');
    return Material(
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
  };
}
