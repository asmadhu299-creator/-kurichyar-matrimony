import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../services/admob_service.dart';

class AdBannerSlot extends StatefulWidget {
  final String adUnitId;
  const AdBannerSlot({super.key, required this.adUnitId});
  @override
  State<AdBannerSlot> createState() => _AdBannerSlotState();
}

class _AdBannerSlotState extends State<AdBannerSlot>
    with AutomaticKeepAliveClientMixin {
  BannerAd? _ad;
  bool _loaded = false;
  bool _dead = false;
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (!await AdMobService.instance.ensureInitialized() || !mounted) return;
    final id = AdMobService.resolveBannerAdUnitId(widget.adUnitId);
    final ad = BannerAd(adUnitId: id, request: const AdRequest(),
      size: AdSize.banner, listener: BannerAdListener(
        onAdLoaded: (value) {
          if (!mounted || !identical(value, _ad)) { value.dispose(); return; }
          if (kDebugMode) debugPrint('[HomeBanner] loaded');
          setState(() => _loaded = true);
        },
        onAdFailedToLoad: (value, error) {
          if (kDebugMode) debugPrint('[HomeBanner] failed ${error.code}: ${error.message}');
          value.dispose();
          if (mounted && identical(value, _ad)) setState(() { _dead = true; _ad = null; });
        },
        onAdOpened: (_) { if (kDebugMode) debugPrint('[HomeBanner] opened'); },
      ));
    _ad = ad;
    await ad.load();
  }

  @override
  void dispose() { _ad?.dispose(); _ad = null; super.dispose(); }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_dead) return const SizedBox.shrink();
    final ad = _ad;
    return Container(height: 50, alignment: Alignment.center,
      color: const Color(0xFFFFF9EE),
      child: _loaded && ad != null
          ? SizedBox(width: 320, height: 50, child: AdWidget(
              key: ObjectKey(ad), ad: ad))
          : const SizedBox.expand());
  }
}
