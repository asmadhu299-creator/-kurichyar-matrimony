import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/admin/widgets/admin_support_contact_tab.dart';

export 'package:kurichiyar_matrimony/core/services/support_contact_service.dart';
export 'package:kurichiyar_matrimony/features/admin/widgets/admin_support_contact_tab.dart';

/// Support & Contact Settings management tab for `kurichiyar_admin_web`.
class AdminSupportContactSettingsTab extends StatelessWidget {
  const AdminSupportContactSettingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminSupportContactTab();
  }
}
