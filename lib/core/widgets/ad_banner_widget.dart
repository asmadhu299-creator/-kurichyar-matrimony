import 'package:flutter/material.dart';
import '../services/admob_service.dart';
import 'community_notes_card.dart';

/// Slot widget that renders the zero-mix Community Notes card (no ad labels).
class AdBannerWidget extends StatelessWidget {
  final String adUnitId;
  final String? customBannerUrl;

  const AdBannerWidget({
    super.key,
    this.adUnitId = AdMobService.androidTestBannerAdUnitId,
    this.customBannerUrl,
  });

  @override
  Widget build(BuildContext context) => const CommunityNotesCard();
}
