import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/config/admin_config.dart';

/// Clean, borderless QR code encoding the official Firebase Hosting web URL.
class PortalQrBadge extends StatelessWidget {
  final double size;
  final String url;

  const PortalQrBadge({
    super.key,
    this.size = 112,
    this.url = AdminConfig.websiteUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: QrImageView(
        data: url,
        version: QrVersions.auto,
        size: size,
        backgroundColor: Colors.white,
      ),
    );
  }
}
