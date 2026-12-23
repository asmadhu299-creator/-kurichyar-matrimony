import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';

/// Clean 4-item BottomNavigationBar for DashboardShell with strict zero-mix labels.
class DashboardBottomNav extends StatelessWidget {
  final int currentTabIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onSelectMatches;

  const DashboardBottomNav({
    super.key,
    required this.currentTabIndex,
    required this.onSelectTab,
    required this.onSelectMatches,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: BottomNavigationBar(
          currentIndex: currentTabIndex.clamp(0, 3),
          onTap: (navIdx) {
            if (navIdx == 0) {
              onSelectTab(0);
            } else if (navIdx == 1) {
              onSelectMatches();
            } else if (navIdx == 2) {
              onSelectTab(2);
            } else if (navIdx == 3) {
              onSelectTab(3);
            }
          },
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: const Color(0xFF000080),
          unselectedItemColor: const Color(0xFF718096),
          iconSize: 22,
          selectedFontSize: 11,
          unselectedFontSize: 10,
          showUnselectedLabels: true,
          items: [
            BottomNavigationBarItem(
              icon: const Icon(Icons.home_outlined),
              activeIcon: const Icon(Icons.home),
              label: AppStrings.of(context, 'tabHome'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.favorite_border),
              activeIcon: const Icon(Icons.favorite),
              label: AppStrings.of(context, 'tabMatches'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.chat_bubble_outline),
              activeIcon: const Icon(Icons.chat),
              label: AppStrings.of(context, 'tabChats'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.person_outline),
              activeIcon: const Icon(Icons.person),
              label: AppStrings.of(context, 'tabProfile'),
            ),
          ],
        ),
      ),
    );
  }
}
