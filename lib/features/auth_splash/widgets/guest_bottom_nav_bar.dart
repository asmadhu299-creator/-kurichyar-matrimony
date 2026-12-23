import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';

/// Clean 3-item BottomNavigationBar for GuestScreen with strict zero-mix labels.
class GuestBottomNavBar extends StatelessWidget {
  final int pageIndex;
  final ValueChanged<int> onSelectPage;

  const GuestBottomNavBar({
    super.key,
    required this.pageIndex,
    required this.onSelectPage,
  });

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: pageIndex.clamp(0, 2),
      onTap: (navIdx) {
        onSelectPage(navIdx);
      },
      selectedItemColor: const Color(0xFF000080),
      unselectedItemColor: const Color(0xFF718096),
      type: BottomNavigationBarType.fixed,
      iconSize: 22,
      selectedFontSize: 11,
      unselectedFontSize: 10,
      showUnselectedLabels: true,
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
          icon: const Icon(Icons.campaign_outlined),
          activeIcon: const Icon(Icons.campaign),
          label: AppStrings.of(context, 'directAds'),
        ),
      ],
    );
  }
}
