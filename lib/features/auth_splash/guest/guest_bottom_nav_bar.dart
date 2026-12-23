import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';

class GuestBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const GuestBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: onTap,
      selectedItemColor: const Color(0xFF000080),
      unselectedItemColor: const Color(0xFF718096),
      type: BottomNavigationBarType.fixed,
      iconSize: 22,
      selectedFontSize: 11,
      unselectedFontSize: 10,
      showUnselectedLabels: true,
      selectedLabelStyle: const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 11,
        letterSpacing: -0.2,
      ),
      unselectedLabelStyle: const TextStyle(
        fontWeight: FontWeight.w500,
        fontSize: 10,
        letterSpacing: -0.2,
      ),
      items: [
        BottomNavigationBarItem(
          icon: const Icon(Icons.hub_outlined),
          activeIcon: const Icon(Icons.hub),
          label: AppStrings.of(context, 'publicHub'),
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.favorite_border),
          activeIcon: const Icon(Icons.favorite),
          label: AppStrings.of(context, 'moietyChecker'),
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.account_tree_outlined),
          activeIcon: const Icon(Icons.account_tree),
          label: AppStrings.of(context, 'familyTree'),
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.campaign_outlined),
          activeIcon: const Icon(Icons.campaign),
          label: AppStrings.of(context, 'directAds'),
        ),
      ],
    );
  }
}
