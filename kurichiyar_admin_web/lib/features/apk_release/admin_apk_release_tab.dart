import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/admin/widgets/admin_app_update_tab.dart';

export 'package:kurichiyar_matrimony/features/admin/widgets/admin_app_update_tab.dart';
export 'package:kurichiyar_matrimony/features/admin/services/admin_app_update_service.dart';
export 'package:kurichiyar_matrimony/features/admin/services/cloud_storage_apk_service.dart';

/// APK Release Management tab for the Admin Web Dashboard (`kurichiyar_admin_web`).
/// Allows inspecting the active stored APK release, deleting the old APK from
/// storage/metadata, and uploading or publishing a replacement APK cleanly.
class AdminApkReleaseTab extends StatelessWidget {
  const AdminApkReleaseTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminAppUpdateTab();
  }
}
