import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/drawer_profile_cache.dart';

/// Gapless cached circular avatar for the DashboardDrawer header.
class DashboardDrawerAvatar extends StatelessWidget {
  final String photoUrl;
  final double size;

  const DashboardDrawerAvatar({
    super.key,
    required this.photoUrl,
    this.size = 72,
  });

  Widget _silhouette() => Container(
        width: size,
        height: size,
        color: const Color(0xFFE2E8F0),
        alignment: Alignment.center,
        child: Icon(
          Icons.person_rounded,
          size: size * 0.56,
          color: const Color(0xFF94A3B8),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final clean = photoUrl.trim();
    final netProvider = DrawerProfileCache.instance.imageProviderFor(clean);

    Widget content;
    if (netProvider != null) {
      content = Image(
        image: netProvider,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _silhouette(),
      );
    } else if (!kIsWeb &&
        clean.isNotEmpty &&
        !clean.startsWith('data:') &&
        File(clean).existsSync()) {
      content = Image.file(
        File(clean),
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _silhouette(),
      );
    } else {
      content = _silhouette();
    }

    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: Colors.white,
        child: content,
      ),
    );
  }
}
