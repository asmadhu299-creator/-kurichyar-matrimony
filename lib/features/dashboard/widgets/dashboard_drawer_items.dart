import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/widgets/overflow_safe_menu_tile.dart';
import '../../cart/my_cart_page.dart';
import '../../community/community_tab_screen.dart';
import '../../notifications/notification_center_screen.dart';
import '../../subscriptions/subscription_page.dart';
import '../../visitors/profile_visitors_page.dart';
import '../edit_profile_sheet.dart';
import '../profile_tab.dart';

/// Navigation items list for DashboardDrawer with strict zero-mix labels.
class DashboardDrawerItems extends StatelessWidget {
  final UserProfile user;
  final VoidCallback onOpenSettings;
  final VoidCallback onLogout;
  const DashboardDrawerItems(
      {super.key,
      required this.user,
      required this.onOpenSettings,
      required this.onLogout});

  @override
  Widget build(BuildContext context) {
    final myProfileTitle = AppStrings.of(context, 'myProfile');
    return ListView(padding: EdgeInsets.zero, children: [
      _item(
          context,
          Icons.person_outline,
          myProfileTitle,
          Colors.indigo,
          () => _push(
                context,
                myProfileTitle,
                ProfileTab(onLoggedOut: () async {
                  await FirebaseAuth.instance.signOut();
                  await MockData().logout();
                }),
              )),
      _item(
          context,
          Icons.notifications_none_rounded,
          AppStrings.of(context, 'notifications'),
          Colors.blue,
          () => _route(context, const NotificationCenterScreen())),
      _item(
          context,
          Icons.groups_outlined,
          AppStrings.of(context, 'samudayam'),
          Colors.indigo,
          () => _route(
              context,
              Scaffold(
                appBar: AppBar(
                  title: Text(AppStrings.of(context, 'samudayam')),
                  backgroundColor: const Color(0xFF000080),
                  foregroundColor: Colors.white,
                ),
                body: const CommunityTabScreen(),
              ))),
      _item(
          context,
          Icons.workspace_premium_rounded,
          AppStrings.of(context, 'premiumPackages'),
          Colors.amber.shade800,
          () => _route(context, SubscriptionPage(currentUser: user))),
      _item(
          context,
          Icons.star_outline_rounded,
          AppStrings.of(context, 'shortlists'),
          Colors.amber.shade900,
          () => _route(context, const MyCartPage())),
      _item(
          context,
          Icons.visibility_outlined,
          AppStrings.of(context, 'profileVisitors'),
          Colors.purple,
          () => _route(context, const ProfileVisitorsPage())),
      _item(
          context,
          Icons.edit_note_rounded,
          AppStrings.of(context, 'editProfile'),
          Colors.teal.shade700,
          () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (_) => EditProfileSheet(user: user))),
      _item(context, Icons.settings_outlined,
          AppStrings.of(context, 'settings'), Colors.blueGrey, onOpenSettings),
      const Divider(height: 1),
      _item(context, Icons.logout_rounded, AppStrings.of(context, 'logout'),
          Colors.red.shade700, onLogout),
      const SizedBox(height: 8),
    ]);
  }

  Widget _item(BuildContext ctx, IconData icon, String label, Color color,
          VoidCallback onTap) =>
      OverflowSafeMenuTile(
        leading: Icon(icon, color: color, size: 22),
        title: label,
        onTap: () {
          Navigator.pop(ctx);
          onTap();
        },
      );

  void _route(BuildContext ctx, Widget page) =>
      Navigator.push(ctx, MaterialPageRoute(builder: (_) => page));

  void _push(BuildContext ctx, String title, Widget body) =>
      _route(ctx, Scaffold(appBar: AppBar(title: Text(title)), body: body));
}
