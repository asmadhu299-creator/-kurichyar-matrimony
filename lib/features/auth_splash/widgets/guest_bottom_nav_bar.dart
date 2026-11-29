import 'package:flutter/material.dart';

/// Clean 3-item BottomNavigationBar for GuestScreen with Family Tree temporarily hidden.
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
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.hub_outlined),
          activeIcon: Icon(Icons.hub),
          label: 'Public Hub',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.favorite_border),
          activeIcon: Icon(Icons.favorite),
          label: 'Checker',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.campaign_outlined),
          activeIcon: Icon(Icons.campaign),
          label: 'Direct Ads',
        ),
      ],
    );
  }
}
