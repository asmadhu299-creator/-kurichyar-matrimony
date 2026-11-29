import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/services/feature_toggle_service.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/widgets/overflow_safe_menu_tile.dart';
import '../../cart/my_cart_page.dart';
import '../../clan_feed/clan_feed_tab.dart';
import '../../moiety_checker/checker_widget.dart';
import '../../notifications/notification_center_screen.dart';
import '../../subscriptions/subscription_page.dart';
import '../../visitors/profile_visitors_page.dart';
import '../edit_profile_sheet.dart';
import '../profile_tab.dart';
import 'dashboard_drawer_header.dart';

/// Drawer navigation menu for signed-in DashboardShell users.
class DashboardDrawer extends StatelessWidget {
  final UserProfile user;
  final VoidCallback onOpenSettings;
  const DashboardDrawer({super.key, required this.user, required this.onOpenSettings});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            DashboardDrawerHeader(user: user),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _item(
                    context,
                    Icons.person_outline,
                    'എന്റെ പ്രൊഫൈൽ',
                    Colors.indigo,
                    () => _push(
                      context,
                      'എന്റെ പ്രൊഫൈൽ',
                      ProfileTab(
                        onLoggedOut: () async {
                          await FirebaseAuth.instance.signOut();
                          await MockData().logout();
                        },
                      ),
                    ),
                  ),
                  _item(
                    context,
                    Icons.notifications_none_rounded,
                    'അറിയിപ്പുകൾ',
                    Colors.blue,
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NotificationCenterScreen(),
                      ),
                    ),
                  ),
                  _item(
                    context,
                    Icons.account_tree_outlined,
                    'കുടുംബമാല',
                    Colors.green.shade700,
                    () => FeatureToggleService.showComingSoonDialog(
                      context,
                      featureName: 'കുടുംബമാല',
                    ),
                  ),
                  _item(
                    context,
                    Icons.compare_arrows_rounded,
                    'ഗോത്ര പൊരുത്തം',
                    Colors.teal,
                    () => _push(
                      context,
                      'ഗോത്ര പൊരുത്തം',
                      const SingleChildScrollView(
                        padding: EdgeInsets.all(16),
                        child: CheckerWidget(isGuest: false),
                      ),
                    ),
                  ),
                  _item(
                    context,
                    Icons.hub_outlined,
                    'തറവാട് ഫീഡ്',
                    Colors.deepOrange,
                    () => _push(context, 'തറവാട് ഫീഡ്', const ClanFeedTab()),
                  ),
                  _item(
                    context,
                    Icons.workspace_premium_rounded,
                    'പ്രീമിയം പാക്കേജുകൾ',
                    Colors.amber.shade800,
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SubscriptionPage(currentUser: user),
                      ),
                    ),
                  ),
                  _item(
                    context,
                    Icons.star_outline_rounded,
                    'ഷോർട്ട് ലിസ്റ്റുകൾ',
                    Colors.amber.shade900,
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const MyCartPage()),
                    ),
                  ),
                  _item(
                    context,
                    Icons.visibility_outlined,
                    'പ്രൊഫൈൽ സന്ദർശിച്ചവർ',
                    Colors.purple,
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ProfileVisitorsPage(),
                      ),
                    ),
                  ),
                  _item(
                    context,
                    Icons.edit_note_rounded,
                    'പ്രൊഫൈൽ തിരുത്തുക',
                    Colors.teal.shade700,
                    () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => EditProfileSheet(user: user),
                    ),
                  ),
                  _item(
                    context,
                    Icons.settings_outlined,
                    'സെറ്റിംഗ്സ്',
                    Colors.blueGrey,
                    onOpenSettings,
                  ),
                  const Divider(height: 1),
                  _item(
                    context,
                    Icons.logout_rounded,
                    'ലോഗ് ഔട്ട്',
                    Colors.red.shade700,
                    () {
                      MockData().logout();
                      Navigator.pushNamedAndRemoveUntil(
                        context,
                        '/guest',
                        (route) => false,
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(BuildContext ctx, IconData icon, String label, Color color, VoidCallback onTap) => OverflowSafeMenuTile(
        leading: Icon(icon, color: color, size: 22),
        title: label,
        onTap: () { Navigator.pop(ctx); onTap(); },
      );

  void _push(BuildContext ctx, String title, Widget body) => Navigator.push(
        ctx,
        MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: body)),
      );
}
