import 'package:flutter/material.dart';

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
          icon: Icon(Icons.account_tree_outlined),
          activeIcon: Icon(Icons.account_tree),
          label: 'കുടുംബമാല',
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
