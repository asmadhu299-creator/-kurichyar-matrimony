import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/admin/widgets/admin_website_ads_tab.dart';

export 'package:kurichiyar_matrimony/features/admin/widgets/admin_website_ads_tab.dart';
export 'package:kurichiyar_matrimony/features/admin/services/admin_website_ads_service.dart';

/// Website Photo & Video Ad management tab for `kurichiyar_admin_web`.
class AdminAdsManagementTab extends StatelessWidget {
  const AdminAdsManagementTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminWebsiteAdsTab();
  }
}
