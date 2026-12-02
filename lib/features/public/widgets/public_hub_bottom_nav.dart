import 'package:flutter/material.dart';
import '../../family_tree/widgets/family_tree_coming_soon_dialog.dart';
import '../../moiety_checker/checker_screen.dart';

class PublicHubBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;

  const PublicHubBottomNav({
    super.key,
    required this.currentIndex,
    required this.onIndexChanged,
  });

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: currentIndex,
      selectedItemColor: const Color(0xFF1E3A8A),
      unselectedItemColor: Colors.grey,
      type: BottomNavigationBarType.fixed,
      onTap: (idx) {
        if (idx == 2) {
          FamilyTreeComingSoonDialog.show(context);
          return;
        }
        onIndexChanged(idx);
        if (idx == 1) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const MoietyCheckerScreen(isGuest: true)),
          );
        }
      },
      items: const [
        BottomNavigationBarItem(icon: Icon(Icons.public), label: 'Public Hub'),
        BottomNavigationBarItem(icon: Icon(Icons.search), label: 'Checker'),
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
