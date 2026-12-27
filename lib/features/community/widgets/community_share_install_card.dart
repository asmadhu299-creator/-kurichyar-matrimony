import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/localization/app_strings.dart';
import 'community_section_card.dart';

/// In-app share card.
class CommunityShareInstallCard extends StatelessWidget {
  const CommunityShareInstallCard({super.key});

  @override
  Widget build(BuildContext context) {
    return CommunitySectionCard(
      icon: Icons.share_outlined,
      title: AppStrings.of(context, 'commSec10Title'),
      child: ElevatedButton.icon(
        onPressed: () => Share.share(AppStrings.of(context, 'commShareMessage')),
        icon: const Icon(Icons.share_rounded, size: 18),
        label: Text(AppStrings.of(context, 'commShareApp')),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF000080),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }
}
