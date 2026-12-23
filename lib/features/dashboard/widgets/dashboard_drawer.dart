import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/mock_data.dart';
import 'dashboard_drawer_header.dart';
import 'dashboard_drawer_items.dart';

/// Drawer navigation menu for signed-in DashboardShell users.
class DashboardDrawer extends StatelessWidget {
  final UserProfile user;
  final VoidCallback onOpenSettings;
  const DashboardDrawer({super.key, required this.user, required this.onOpenSettings});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            DashboardDrawerHeader(user: user),
            Expanded(
              child: DashboardDrawerItems(
                user: user,
                onOpenSettings: onOpenSettings,
                onLogout: () async {
                  await MockData().logout();
                  if (!context.mounted) return;
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    '/guest',
                    (route) => false,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
