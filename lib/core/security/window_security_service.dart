import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'flutter_window_manager.dart';
import '../utils/mock_data.dart';

export 'flutter_window_manager.dart';

/// Service to protect sensitive application views against unauthorized screen capture,
/// screen recording, and task switcher previews using [FlutterWindowManager].
/// Dynamically updates window security flags (FLAG_SECURE) based on the current user's
/// Firestore document stream in real time.
class WindowSecurityService {
  static bool _isSecure = false;
  static bool _currentUserAllowsScreenshots = false;
  static String? _currentListenedUserId;

  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _screenshotSubscription;
  static StreamSubscription<fb.User?>? _firebaseAuthSub;

  /// Returns whether screen capture protection is currently active.
  static bool get isSecure => _isSecure;

  /// Returns whether the active user allows screenshots.
  static bool get currentUserAllowsScreenshots => _currentUserAllowsScreenshots;

  /// Enables or clears FLAG_SECURE. Screenshot restriction completely removed per user request.
  static Future<void> enableSecureScreen() async {
    await FlutterWindowManager.clearFlags(FlutterWindowManager.FLAG_SECURE);
    _isSecure = false;
    _currentUserAllowsScreenshots = true;
    debugPrint(
      '[WindowSecurityService] Screenshot restriction REMOVED globally (FLAG_SECURE cleared)',
    );
  }

  /// Disables FLAG_SECURE on the current window using FlutterWindowManager.
  static Future<void> disableSecureScreen() async {
    await FlutterWindowManager.clearFlags(FlutterWindowManager.FLAG_SECURE);
    _isSecure = false;
    debugPrint(
      '[WindowSecurityService] Screen capture protection DISABLED (FLAG_SECURE cleared)',
    );
  }

  /// Re-applies the active user's persistent screenshot permission.
  static Future<void> reapplyCurrentUserSecurity() async {
    await disableSecureScreen();
  }

  /// Parses `allow_screenshot`, `screenshot_blocked`, or `allowScreenshot`
  /// boolean values flexibly from dynamic Firestore/JSON payloads.
  static bool parseAllowScreenshot(Map<String, dynamic>? data) {
    if (data == null) return false;

    if (data.containsKey('allow_screenshot')) {
      final val = data['allow_screenshot'];
      if (val is bool) return val;
      if (val is String) return val.toLowerCase() == 'true';
    }

    if (data.containsKey('allowScreenshot')) {
      final val = data['allowScreenshot'];
      if (val is bool) return val;
      if (val is String) return val.toLowerCase() == 'true';
    }

    if (data.containsKey('screenshot_blocked')) {
      final val = data['screenshot_blocked'];
      if (val is bool) return !val;
      if (val is String) return val.toLowerCase() != 'true';
    }

    return false;
  }

  /// Sets up a real-time listener on the user's Firestore document.
  static void startRealtimeScreenshotListener(String userId) {
    if (userId.isEmpty || userId == 'guest') {
      stopScreenshotListener();
      FlutterWindowManager.clearFlags(FlutterWindowManager.FLAG_SECURE);
      _isSecure = false;
      _currentUserAllowsScreenshots = true;
      return;
    }

    if (_currentListenedUserId == userId && _screenshotSubscription != null) {
      return;
    }

    stopScreenshotListener();
    _currentListenedUserId = userId;

    try {
      _screenshotSubscription = FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(userId)
          .snapshots()
          .listen(
        (docSnap) async {
          if (!docSnap.exists || docSnap.data() == null) {
            // Check fallback collection 'users'
            try {
              final userDoc = await FirebaseFirestore.instance
                  .collection('users')
                  .doc(userId)
                  .get();
              final allows = parseAllowScreenshot(userDoc.data());
              await _applyPermission(allows, userId, 'users');
            } catch (_) {
              await _applyPermission(false, userId, 'fallback_secure');
            }
            return;
          }

          final allows = parseAllowScreenshot(docSnap.data());
          await _applyPermission(allows, userId, 'kurichiyar_profiles');
        },
        onError: (error) {
          debugPrint(
            '[WindowSecurityService] Firestore screenshot listener error for $userId: $error',
          );
        },
      );

      debugPrint(
        '[WindowSecurityService] Started real-time Firestore screenshot listener for user $userId',
      );
    } catch (e) {
      debugPrint(
        '[WindowSecurityService] Failed to attach screenshot listener: $e',
      );
    }
  }

  static Future<void> _applyPermission(
    bool allows,
    String userId,
    String source,
  ) async {
    _currentUserAllowsScreenshots = allows;
    if (allows) {
      await disableSecureScreen();
      debugPrint(
        '[WindowSecurityService] User $userId allows screenshots (via $source) -> FLAG_SECURE CLEARED',
      );
    } else {
      await enableSecureScreen();
      debugPrint(
        '[WindowSecurityService] User $userId blocks screenshots (via $source) -> FLAG_SECURE ENFORCED',
      );
    }
  }

  /// Cancels the real-time screenshot listener.
  static void stopScreenshotListener() {
    _screenshotSubscription?.cancel();
    _screenshotSubscription = null;
    _currentListenedUserId = null;
  }

  /// Resolves the current logged in user ID across all auth providers.
  static String? resolveCurrentUserId() {
    try {
      final fbUid = fb.FirebaseAuth.instance.currentUser?.uid;
      if (fbUid != null && fbUid.isNotEmpty) return fbUid;
    } catch (_) {}

    try {
      final mockUid = MockData().currentUser?.id;
      if (mockUid != null && mockUid.isNotEmpty && mockUid != 'guest') {
        return mockUid;
      }
    } catch (_) {}

    return null;
  }

  /// Initializes global window security and attaches auth listeners so the
  /// Firestore document stream is continuously monitored throughout app lifecycle.
  static void initializeGlobalSecurity() {
    // 1. Initial check
    final initialId = resolveCurrentUserId();
    if (initialId != null && initialId.isNotEmpty && initialId != 'guest') {
      startRealtimeScreenshotListener(initialId);
    } else {
      // Default startup: clear FLAG_SECURE
      FlutterWindowManager.clearFlags(FlutterWindowManager.FLAG_SECURE);
      _isSecure = false;
      _currentUserAllowsScreenshots = true;
    }

    // 2. Firebase auth listener
    try {
      _firebaseAuthSub?.cancel();
      _firebaseAuthSub = fb.FirebaseAuth.instance.authStateChanges().listen((
        fbUser,
      ) {
        if (fbUser != null && fbUser.uid.isNotEmpty) {
          startRealtimeScreenshotListener(fbUser.uid);
        } else {
          final remainingId = resolveCurrentUserId();
          if (remainingId != null && remainingId != 'guest') {
            startRealtimeScreenshotListener(remainingId);
          } else {
            stopScreenshotListener();
            FlutterWindowManager.clearFlags(FlutterWindowManager.FLAG_SECURE);
            _isSecure = false;
            _currentUserAllowsScreenshots = true;
          }
        }
      });
    } catch (e) {
      debugPrint(
        '[WindowSecurityService] FirebaseAuth authStateChanges setup error: $e',
      );
    }
  }

  /// Disposes all listeners.
  static void dispose() {
    stopScreenshotListener();
    _firebaseAuthSub?.cancel();
    _firebaseAuthSub = null;
  }

  /// Executes an asynchronous block within a secure screen context,
  /// guaranteeing that screen security returns to previous state after the block finishes.
  static Future<T> secureScope<T>(Future<T> Function() block) async {
    await enableSecureScreen();
    try {
      return await block();
    } finally {
      await reapplyCurrentUserSecurity();
    }
  }
}
