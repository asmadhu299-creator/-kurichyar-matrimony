import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

bool _isGlobalErrorHandlersConfigured = false;
int _firebaseErrorLogCount = 0;
final Set<String> _loggedErrorSignatures = {};

/// Error categories for structured diagnostic reporting.
enum AppErrorCategory {
  framework,
  async,
  startup,
  firebase,
  network,
  auth,
  database,
  navigation,
  webrtc,
  general,
}

/// Redacts sensitive information like passwords, OTPs, tokens, and private keys.
String sanitizeErrorMessage(String input) {
  if (input.isEmpty) return input;
  var sanitized = input;

  // Redact Passwords
  sanitized = sanitized.replaceAll(
    RegExp(r'(password|passwd|pwd)\s*[:=]\s*["' "'" r']?[^\s"&]+', caseSensitive: false),
    r'\1=[REDACTED_PASSWORD]',
  );

  // Redact OTPs and Verification Codes
  sanitized = sanitized.replaceAll(
    RegExp(r'\b(otp|code|pin|token)\s*[:=]\s*["' "'" r']?\d{4,8}', caseSensitive: false),
    r'\1=[REDACTED_OTP]',
  );

  // Redact Bearer Tokens and Authorization Headers
  sanitized = sanitized.replaceAll(
    RegExp(r'Bearer\s+[A-Za-z0-9\-._~+/]+=*', caseSensitive: false),
    'Bearer [REDACTED_TOKEN]',
  );

  // Redact Private Keys / API Keys
  sanitized = sanitized.replaceAll(
    RegExp(r'(api_key|secret|private_key)\s*[:=]\s*["' "'" r']?[^\s"&]+', caseSensitive: false),
    r'\1=[REDACTED_KEY]',
  );

  return sanitized;
}

/// Centralized, idempotent setup for app-wide crash boundaries and error catching.
void configureGlobalErrorHandlers() {
  if (_isGlobalErrorHandlersConfigured) return;
  _isGlobalErrorHandlersConfigured = true;

  FlutterError.onError = (details) {
    FlutterError.dumpErrorToConsole(details);
    logFrameworkError(details);
  };

  PlatformDispatcher.instance.onError = (error, stackTrace) {
    logAsyncError(error, stackTrace);
    return true;
  };

  ErrorWidget.builder = (details) => Directionality(
        textDirection: TextDirection.ltr,
        child: Material(
          color: const Color(0xFFF8F9FA),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Color(0xFFD32F2F),
                        size: 56,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'ആപ്പിൽ ഒരു തകരാർ സംഭവിച്ചു',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1F2937),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'An unexpected runtime issue was caught safely.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF4B5563),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Text(
                          sanitizeErrorMessage(details.exceptionAsString()),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: Color(0xFFDC2626),
                          ),
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Logs categorized, sanitized errors to Firebase Firestore with local fallback.
Future<void> logErrorToFirebase(
  String errorMessage, {
  AppErrorCategory category = AppErrorCategory.general,
}) async {
  final cleanMessage = sanitizeErrorMessage(errorMessage);
  debugPrint('[AppErrorLogger - ${category.name.toUpperCase()}]: $cleanMessage');

  if (_firebaseErrorLogCount >= 5) return;
  final sig = cleanMessage.length > 50 ? cleanMessage.substring(0, 50) : cleanMessage;
  if (!_loggedErrorSignatures.add(sig)) return;
  _firebaseErrorLogCount++;

  if (Firebase.apps.isEmpty) {
    debugPrint('[AppErrorLogger]: Firebase not initialized. Saved error locally.');
    return;
  }

  try {
    String user = 'Guest';
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      user = currentUser?.email ?? currentUser?.uid ?? 'Guest';
    } catch (_) {}

    await FirebaseFirestore.instance.collection('app_error_logs').add({
      'category': category.name,
      'error_message': cleanMessage,
      'user_affected': user,
      'created_at': FieldValue.serverTimestamp(),
    }).timeout(const Duration(seconds: 4));
  } catch (e) {
    debugPrint('[AppErrorLogger]: Firestore logging fallback notice: $e');
  }
}

void logFrameworkError(FlutterErrorDetails details) {
  logErrorToFirebase(
    details.exceptionAsString(),
    category: AppErrorCategory.framework,
  );
}

void logAsyncError(Object error, StackTrace? stackTrace) {
  logErrorToFirebase(
    '$error\n${stackTrace ?? ""}',
    category: AppErrorCategory.async,
  );
}

void logStartupError(Object error, StackTrace? stackTrace) {
  logErrorToFirebase(
    'Startup Error: $error\n${stackTrace ?? ""}',
    category: AppErrorCategory.startup,
  );
}

void logFirebaseError(Object error, StackTrace? stackTrace) {
  logErrorToFirebase(
    'Firebase Error: $error\n${stackTrace ?? ""}',
    category: AppErrorCategory.firebase,
  );
}

void logNetworkError(Object error, StackTrace? stackTrace) {
  logErrorToFirebase(
    'Network Error: $error\n${stackTrace ?? ""}',
    category: AppErrorCategory.network,
  );
}

void logAuthError(Object error, StackTrace? stackTrace) {
  logErrorToFirebase(
    'Auth Error: $error\n${stackTrace ?? ""}',
    category: AppErrorCategory.auth,
  );
}

void logDatabaseError(Object error, StackTrace? stackTrace) {
  logErrorToFirebase(
    'Database Error: $error\n${stackTrace ?? ""}',
    category: AppErrorCategory.database,
  );
}

void logNavigationError(Object error, StackTrace? stackTrace) {
  logErrorToFirebase(
    'Navigation Error: $error\n${stackTrace ?? ""}',
    category: AppErrorCategory.navigation,
  );
}

void logWebRtcError(Object error, StackTrace? stackTrace) {
  logErrorToFirebase(
    'WebRTC Error: $error\n${stackTrace ?? ""}',
    category: AppErrorCategory.webrtc,
  );
}
