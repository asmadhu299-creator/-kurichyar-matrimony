import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/widgets/notification_bell_icon.dart';

class GuestAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenRegister;

  const GuestAppBar({
    super.key,
    required this.title,
    required this.onOpenSettings,
    required this.onOpenRegister,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      backgroundColor: const Color(0xFF000080),
      elevation: 2,
      actions: [
        const NotificationBellIcon(),
        IconButton(
          icon: const Icon(Icons.settings_outlined, color: Colors.white),
          tooltip: AppStrings.of(context, 'settings'),
          onPressed: onOpenSettings,
        ),
        IconButton(
          icon: const Icon(Icons.person_add_alt_1, color: Colors.amber),
          tooltip: AppStrings.of(context, 'register'),
          onPressed: onOpenRegister,
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}
