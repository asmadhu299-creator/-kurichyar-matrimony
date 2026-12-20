import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/services/admob_service.dart';
import '../../../core/services/verified_entitlement_registry.dart';

/// Shows an interstitial ad (when non-premium & mobile) before opening Matches tab.
void openMatchesWithInterstitial(VoidCallback onOpen) {
  final me = MockData().currentUser;
  if (kIsWeb || (me != null && VerifiedEntitlementRegistry.isActiveFor(me))) {
    onOpen();
    return;
  }
  final adUnitId = AdMobService.resolveInterstitialAdUnitId();
  if (adUnitId.isEmpty) {
    onOpen();
    return;
  }
  InterstitialAd.load(
    adUnitId: adUnitId,
    request: const AdRequest(),
    adLoadCallback: InterstitialAdLoadCallback(
      onAdLoaded: (ad) {
        ad.show();
        onOpen();
      },
      onAdFailedToLoad: (_) => onOpen(),
    ),
  );
}
