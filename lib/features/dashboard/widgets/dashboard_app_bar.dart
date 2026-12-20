import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/services/support_unread_service.dart';
import '../../../core/services/update_checker.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/widgets/coin_flip_logo.dart';
import '../../../core/widgets/notification_bell_icon.dart';
import '../../../l10n/app_localizations.dart';
import '../../support/user_support_chat_screen.dart';

/// Top AppBar for DashboardShell showing title, alerts, support, and settings.
class DashboardAppBar extends StatefulWidget implements PreferredSizeWidget {
  final String title;
  final VoidCallback onOpenSettings;

  const DashboardAppBar({
    super.key,
    required this.title,
    required this.onOpenSettings,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  State<DashboardAppBar> createState() => _DashboardAppBarState();
}

class _DashboardAppBarState extends State<DashboardAppBar> {
  late final Future<bool> _updateCheck;

  @override
  void initState() {
    super.initState();
    _updateCheck = UpdateChecker.checkForUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppBar(
      title: Row(
        children: [
          const CoinFlipLogoWidget(size: 32),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ],
      ),
      backgroundColor: const Color(0xFF000080),
      foregroundColor: Colors.white,
      actions: [
        const NotificationBellIcon(),
        ValueListenableBuilder<int>(
          valueListenable: SupportUnreadService.instance.unreadCount,
          builder: (_, unread, __) => Badge(
            isLabelVisible: unread > 0,
            label: Text(unread > 99 ? '99+' : '$unread'),
            backgroundColor: Colors.red,
            child: IconButton(
              icon: const Icon(Icons.support_agent),
              tooltip: l10n?.helpAndSupport ?? 'Help & Support',
              onPressed: () {
                final uid = FirebaseAuth.instance.currentUser?.uid ??
                    MockData().currentUser?.id ??
                    '';
                final name = MockData().currentUser?.name ?? 'User';
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        UserSupportChatScreen(userId: uid, userName: name),
                  ),
                );
              },
            ),
          ),
        ),
        FutureBuilder<bool>(
          future: _updateCheck,
          builder: (_, snap) => Badge(
            isLabelVisible: snap.data ?? false,
            backgroundColor: Colors.blue,
            smallSize: 9,
            child: IconButton(
              icon: const Icon(Icons.settings_outlined),
              onPressed: widget.onOpenSettings,
            ),
          ),
        ),
      ],
    );
  }
}
