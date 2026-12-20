import '../utils/mock_data.dart';
import 'verified_entitlement_registry.dart';
import 'in_app_plan_sync_service.dart';

class AdStatusService {
  static final AdStatusService instance = AdStatusService._internal();
  AdStatusService._internal();

  /// Checks if the user is a premium subscriber or holds an active 1-year pass (GuestPass99 / AdFree).
  /// Ad-free users get a 100% ad-free experience (no AdMob ads shown).
  bool get isPremiumUser {
    final user = MockData().currentUser;
    return user != null && VerifiedEntitlementRegistry.isActiveFor(user);
  }

  /// Async check for active 1-year pass or local ad-free preference.
  Future<bool> isAdFree() async {
    if (isPremiumUser) return true;
    final entitlement = await InAppPlanSyncService.instance.resolveEntitlements();
    return entitlement.isAdFreeGuest;
  }
}
