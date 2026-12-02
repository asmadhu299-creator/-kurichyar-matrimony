import 'package:flutter/material.dart';
import '../../../core/widgets/notification_bell_icon.dart';
import '../../auth_splash/guest/guest_navigation_actions.dart';
import '../../clan_feed/widgets/tharavadu_story_tray.dart';
import 'public_hub_desk_row.dart';
import 'public_hub_hero_section.dart';
import 'public_hub_match_section.dart';
import 'public_hub_profiles_list.dart';

class PublicHubAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PublicHubAppBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: const Color(0xFF1E3A8A),
      elevation: 0,
      leading: const Icon(Icons.menu, color: Colors.white),
      title: const Text(
        'Kurichiyar Matrimony',
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
      ),
      actions: [
        const NotificationBellIcon(),
        IconButton(
          icon: const Icon(Icons.settings_outlined, color: Colors.white),
          tooltip: 'ക്രമീകരണങ്ങൾ (Settings)',
          onPressed: () => GuestNavigationActions.openGuestSettings(context),
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}

class PublicHubBody extends StatelessWidget {
  final ScrollController scrollController;
  final List<Map<String, dynamic>> profiles;
  final bool isLoading;
  final bool isLoadingMore;

  const PublicHubBody({
    super.key,
    required this.scrollController,
    required this.profiles,
    required this.isLoading,
    required this.isLoadingMore,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: scrollController,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PublicHubHeroSection(),
          const SizedBox(height: 14),
          const TharavaduStoryTray(isGuest: true),
          const SizedBox(height: 14),
          const PublicHubDeskRow(),
          const SizedBox(height: 20),
          const PublicHubMatchSection(),
          const SizedBox(height: 20),
          const Text(
            'പൊതു പ്രൊഫൈലുകൾ (Public Profiles)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
          const SizedBox(height: 12),
          PublicHubProfilesList(
            profiles: profiles,
            isLoading: isLoading,
            isLoadingMore: isLoadingMore,
          ),
        ],
      ),
    );
  }
}
