import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../family_tree/family_tree_navigation_helper.dart';
import '../../moiety_checker/checker_screen.dart';
import 'community_events_sheet.dart';

/// Modular action cards widget for HomeTab with strict zero-mix labels.
class HomeActionCards extends StatelessWidget {
  final bool isFamilyTreeEnabled;

  const HomeActionCards({
    super.key,
    required this.isFamilyTreeEnabled,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        children: [
          if (isFamilyTreeEnabled) ...[
            Expanded(
              child: _card(
                icon: Icons.nature_people,
                color: Colors.green,
                title: AppStrings.of(context, 'familyTree'),
                onTap: () => handleFamilyTreeNavigation(context),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: _card(
              icon: Icons.favorite_rounded,
              color: Colors.pink,
              title: AppStrings.of(context, 'moietyChecker'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const MoietyCheckerScreen(isGuest: false),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _card(
              icon: Icons.event_available,
              color: Colors.indigo,
              title: AppStrings.of(context, 'events'),
              onTap: () => showModalBottomSheet(
                context: context,
                backgroundColor: const Color(0xFF1E1E1E),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                builder: (_) => const CommunityEventsSheet(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({
    required IconData icon,
    required Color color,
    required String title,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
