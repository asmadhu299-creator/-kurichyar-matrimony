import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Centralized service to manage one-time first-use Malayalam helper cards and tooltips.
/// Ensures introductory guidance is shown ONLY once on the very first interaction or launch,
/// and permanently dismissed in SharedPreferences afterwards.
class FirstUseHelperService {
  FirstUseHelperService._internal();
  static final FirstUseHelperService instance = FirstUseHelperService._internal();

  static const String prefix = 'first_use_seen_';

  // Standard Feature Keys
  static const String homeIntro = 'home_intro';
  static const String supportChatIntro = 'support_chat_intro';
  static const String tharavaduDeckIntro = 'tharavadu_deck_intro';
  static const String liveVoiceIntro = 'live_voice_intro';
  static const String moietyCheckerIntro = 'moiety_checker_intro';
  static const String familyRegistrationIntro = 'family_registration_intro';
  static const String publicHubIntro = 'public_hub_intro';

  // Fast in-memory cache to prevent layout flicker
  final Map<String, bool> _inMemoryCache = {};

  /// Checks if the feature is being used for the very first time.
  /// Returns `true` if never seen/dismissed before, `false` otherwise.
  Future<bool> isFirstUse(String featureKey) async {
    if (_inMemoryCache.containsKey(featureKey)) {
      return !(_inMemoryCache[featureKey] ?? false);
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getBool('$prefix$featureKey') ?? false;
      _inMemoryCache[featureKey] = seen;
      return !seen;
    } catch (e) {
      debugPrint('FirstUseHelperService isFirstUse error: $e');
      return false; // Fail safe to avoid showing unwanted popups on error
    }
  }

  /// Synchronous in-memory check if already cached.
  bool? isFirstUseSync(String featureKey) {
    if (_inMemoryCache.containsKey(featureKey)) {
      return !(_inMemoryCache[featureKey] ?? false);
    }
    return null;
  }

  /// Permanently dismisses the helper card for this feature.
  /// Once dismissed, it will NEVER appear again for this user.
  Future<void> markAsDismissed(String featureKey) async {
    _inMemoryCache[featureKey] = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$prefix$featureKey', true);
      debugPrint('FirstUseHelperService: Feature "$featureKey" permanently dismissed.');
    } catch (e) {
      debugPrint('FirstUseHelperService markAsDismissed error: $e');
    }
  }

  /// Resets a helper key (useful for unit testing or debug settings).
  Future<void> resetHelper(String featureKey) async {
    _inMemoryCache.remove(featureKey);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$prefix$featureKey');
    } catch (_) {}
  }

  /// Resets all helper keys.
  Future<void> resetAllHelpers() async {
    _inMemoryCache.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith(prefix));
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (_) {}
  }
}

