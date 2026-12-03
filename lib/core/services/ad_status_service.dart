import 'package:shared_preferences/shared_preferences.dart';
import '../utils/mock_data.dart';

class AdStatusService {
  static final AdStatusService instance = AdStatusService._internal();
  AdStatusService._internal();

  /// Checks if the user is a premium subscriber or holds an active 1-year pass (GuestPass99 / AdFree).
  /// Ad-free users get a 100% ad-free experience (no AdMob ads shown).
  bool get isPremiumUser {
    final user = MockData().currentUser;
    if (user != null && (user.isPremium || user.planTier == 'GuestPass99')) {
      return true;
    }
    return false;
  }

  /// Async check for active 1-year pass or local ad-free preference.
  Future<bool> isAdFree() async {
    if (isPremiumUser) return true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('guest_ad_free') == true) return true;
      final until = prefs.getString('guest_pass_until');
      if (until != null) {
        final expiry = DateTime.tryParse(until);
        if (expiry != null && expiry.isAfter(DateTime.now())) return true;
      }
    } catch (_) {}
    return false;
  }
}
