import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/email_helper.dart';
import '../../../core/utils/photo_helper.dart';

/// Header banner inside DashboardDrawer displaying user name, contact, and avatar.
class DashboardDrawerHeader extends StatelessWidget {
  final UserProfile user;
  const DashboardDrawerHeader({super.key, required this.user});

  String _subtitle() {
    final email = getSafeEmail(user.email);
    if (email.isNotEmpty) return email;
    final phone = user.guardianPhone?.trim() ?? user.publicDisplayNumber?.trim() ?? '';
    if (phone.isNotEmpty) return phone.startsWith('+91') ? phone : '+91 $phone';
    final shortId = user.id.length >= 6 ? user.id.substring(0, 6) : user.id;
    return 'KM-${shortId.toUpperCase()}';
  }

  ImageProvider _avatarImage() {
    final photo = getSafePhotoUrl(user);
    if (photo.startsWith('http')) return NetworkImage(photo);
    if (photo.isNotEmpty && File(photo).existsSync()) {
      return FileImage(File(photo));
    }
    return const AssetImage('assets/images/default_avatar.png');
  }

  @override
  Widget build(BuildContext context) {
    final displayName = (user.name.isNotEmpty && user.name != 'അംഗം' && user.name != 'Unknown')
        ? user.name
        : (getSafeEmail(user.email).isNotEmpty ? getSafeEmail(user.email) : user.name);

    return UserAccountsDrawerHeader(
      decoration: const BoxDecoration(color: Color(0xFF000080)),
      accountName: Text(displayName, style: const TextStyle(fontWeight: FontWeight.bold)),
      accountEmail: Text(_subtitle()),
      currentAccountPicture: CircleAvatar(
        backgroundColor: Colors.white,
        backgroundImage: _avatarImage(),
      ),
    );
  }
}
