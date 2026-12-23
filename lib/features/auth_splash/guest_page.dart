import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../public/web_landing_page.dart';
import '../../core/localization/app_strings.dart';
import '../../core/services/feature_toggle_service.dart';
import '../../core/widgets/notification_bell_icon.dart';
import '../../features/family_tree/family_tree_disabled_view.dart';
import '../moiety_checker/checker_screen.dart';
import 'widgets/guest_bottom_nav_bar.dart';
import 'widgets/guest_direct_ads_tab.dart';
import 'widgets/guest_maintenance_view.dart';
import 'widgets/guest_public_hub_tab.dart';
import 'widgets/guest_session_helper.dart';

export 'widgets/guest_auth_bottom_sheet.dart';
export 'widgets/guest_direct_ads_tab.dart';
export 'widgets/guest_public_hub_tab.dart';

class GuestScreen extends StatefulWidget {
  final bool isForced;
  final bool isMalayalam;
  const GuestScreen({super.key, this.isForced = false, this.isMalayalam = false});

  @override
  State<GuestScreen> createState() => _GuestScreenState();
}

class _GuestScreenState extends State<GuestScreen> {
  int _selectedIndex = 0;
  bool _isMaintenance = false;
  bool _isPendingApproval = false;
  DateTime? _lastBackPress;

  @override
  void initState() { super.initState(); _refreshState(); }

  Future<void> _refreshState() async {
    final maint = await GuestSessionHelper.isMaintenanceActive();
    if (mounted && maint != _isMaintenance) setState(() => _isMaintenance = maint);
    if (mounted) {
      await GuestSessionHelper.checkPendingStatus(context, (p) => mounted ? setState(() => _isPendingApproval = p) : null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return const WebLandingPage();
    if (_isMaintenance) return GuestMaintenanceView(onRefresh: _refreshState);
    final titles = [
      AppStrings.of(context, 'publicHub'),
      AppStrings.of(context, 'moietyChecker'),
      AppStrings.of(context, 'directAds'),
    ];
    final pages = [
      GuestPublicHubFeedTab(
        onNavigateToChecker: () => setState(() => _selectedIndex = 1),
        onNavigateToFamilyTree: () => FeatureToggleService.showComingSoonDialog(
          context,
          featureName: AppStrings.of(context, 'familyTree'),
        ),
        isPendingApproval: _isPendingApproval,
      ),
      const MoietyCheckerScreen(isGuest: true),
      const GuestDirectAdsTab(),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selectedIndex != 0) { setState(() => _selectedIndex = 0); return; }
        final now = DateTime.now();
        if (_lastBackPress == null || now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
          _lastBackPress = now;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppStrings.of(context, 'exitHint'))),
          );
          return;
        }
        SystemNavigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(titles[_selectedIndex], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          backgroundColor: const Color(0xFF000080),
          actions: [
            const NotificationBellIcon(),
            IconButton(icon: const Icon(Icons.settings_outlined, color: Colors.white), onPressed: () => GuestSessionHelper.openSettings(context)),
            IconButton(icon: const Icon(Icons.person_add_alt_1, color: Colors.amber), onPressed: () => GuestSessionHelper.openRegistration(context, isPendingApproval: _isPendingApproval)),
          ],
        ),
        body: IndexedStack(index: _selectedIndex, children: pages),
        bottomNavigationBar: GuestBottomNavBar(pageIndex: _selectedIndex, onSelectPage: (i) => setState(() => _selectedIndex = i)),
      ),
    );
  }
}

typedef PublicHubPage = GuestPublicHubFeedTab;
typedef MoietyCheckerPage = MoietyCheckerScreen;
typedef FamilyTreePage = FamilyTreeDisabledView;
typedef DirectAdsPage = GuestDirectAdsTab;
