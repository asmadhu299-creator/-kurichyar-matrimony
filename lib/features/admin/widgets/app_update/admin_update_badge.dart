import 'package:flutter/material.dart';
import '../../services/cloud_storage_apk_service.dart';

/// Compact status badge shared across Admin APK / Version Control cards.
class AdminUpdateBadge extends StatelessWidget {
  final String label;
  final Color textColor;
  final Color bgColor;

  const AdminUpdateBadge({
    super.key,
    required this.label,
    required this.textColor,
    required this.bgColor,
  });

  static String storageProviderLabel(String apkUrl) {
    switch (CloudStorageApkService.detectProvider(apkUrl)) {
      case ApkStorageProvider.firebaseStorage:
        return 'Firebase Storage';
      case ApkStorageProvider.supabaseStorage:
        return 'Supabase Storage';
      case ApkStorageProvider.external:
        return 'External URL';
      case ApkStorageProvider.none:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
