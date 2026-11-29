import 'package:flutter/material.dart';

/// Bottom navigation bar for Agent/Admin dashboard shell.
class AgentDashboardNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AgentDashboardNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: onTap,
      type: BottomNavigationBarType.fixed,
      selectedItemColor: Colors.indigo.shade900,
      unselectedItemColor: Colors.grey.shade600,
      iconSize: 22,
      selectedFontSize: 11,
      unselectedFontSize: 10,
      showUnselectedLabels: true,
      items: const [
        BottomNavigationBarItem(icon: Icon(Icons.pending_actions), label: 'Review Queue'),
        BottomNavigationBarItem(icon: Icon(Icons.verified), label: 'Forwarded'),
        BottomNavigationBarItem(icon: Icon(Icons.group), label: 'Clients'),
        BottomNavigationBarItem(icon: Icon(Icons.screen_search_desktop), label: 'Viewer'),
        BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Admin'),
      ],
    );
  }
}
