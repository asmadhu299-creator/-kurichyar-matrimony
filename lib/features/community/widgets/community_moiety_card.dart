import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../moiety_checker/checker_screen.dart';
import 'community_section_card.dart';

/// Section 3: Moiety rules guidance linking directly to existing MoietyCheckerScreen.
class CommunityMoietyCard extends StatelessWidget {
  const CommunityMoietyCard({super.key});

  @override
  Widget build(BuildContext context) {
    return CommunitySectionCard(
      icon: Icons.favorite_outline_rounded,
      title: AppStrings.of(context, 'commSec3Title'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.of(context, 'commSec3Body'),
            style: const TextStyle(
              fontSize: 13.5,
              color: Color(0xFF1E293B),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const MoietyCheckerScreen(isGuest: true),
              ),
            ),
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: Text(
              AppStrings.of(context, 'commOpenChecker'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF000080),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
