import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../../core/utils/mock_data.dart';

/// Shows an interstitial ad (when non-premium & mobile) before opening Matches tab.
void openMatchesWithInterstitial(VoidCallback onOpen) {
  final me = MockData().currentUser;
  if (kIsWeb || (me != null && me.isPremium)) {
    onOpen();
    return;
  }
  InterstitialAd.load(
    adUnitId: 'ca-app-pub-3940256099942544/1033173712',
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
