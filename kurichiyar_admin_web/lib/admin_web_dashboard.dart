import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/admin/admin_web_portal_screen.dart';

export 'package:kurichiyar_matrimony/features/admin/admin_web_portal_screen.dart';
export 'features/ads/admin_website_ads_tab.dart';
export 'features/apk_release/admin_apk_release_tab.dart';
export 'features/approvals/admin_approvals_tab.dart';
export 'features/support_settings/admin_support_contact_tab.dart';

/// Main Admin Web Dashboard entry widget for `kurichiyar_admin_web`.
class AdminWebDashboard extends StatelessWidget {
  final int initialTabIndex;

  const AdminWebDashboard({super.key, this.initialTabIndex = 0});

  @override
  Widget build(BuildContext context) {
    return AdminWebPortalScreen(initialTabIndex: initialTabIndex);
  }
}
