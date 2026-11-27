import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../moiety_checker/checker_screen.dart';
import '../family_tree/family_registration_screen.dart';
import '../../core/services/in_app_update_service.dart';
import '../../core/services/registration_route_helper.dart';
import '../../core/services/feature_toggle_service.dart';
import 'widgets/guest_public_hub_tab.dart';
import 'widgets/guest_direct_ads_tab.dart';
import 'widgets/guest_auth_bottom_sheet.dart';
import '../../core/widgets/notification_bell_icon.dart';
import '../settings/guest_settings_screen.dart';
import '../../core/services/biometric_auth_service.dart';

export 'widgets/guest_auth_bottom_sheet.dart';
export 'widgets/guest_public_hub_tab.dart';
export 'widgets/guest_direct_ads_tab.dart';

class GuestScreen extends StatefulWidget {
  final bool isForced;
  final bool isMalayalam;

  const GuestScreen({
    super.key,
    this.isForced = false,
    this.isMalayalam = false,
  });

  @override
  State<GuestScreen> createState() => _GuestScreenState();
}

class _GuestScreenState extends State<GuestScreen> {
  int _selectedIndex = 0;
  bool _isMaintenance = false;
  bool _isPendingApproval = false;

  @override
  void initState() {
    super.initState();
    _checkMaintenance();
    
    final currentUser = FirebaseAuth.instance.currentUser;
    _checkPendingStatus(currentUser?.uid);
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _checkPendingStatus(String? userId) async {
    try {
      final regResult = await RegistrationRouteHelper.checkUserRegistrationDetails();
      if (!mounted) return;

      // Agent bypasses pending screen
      if (regResult.category == RegisteredCategory.agent) {
        if (regResult.status == 'rejected') {
          Navigator.pushReplacementNamed(context, '/verification_pending');
        } else {
          Navigator.pushReplacementNamed(context, '/agent_dashboard');
        }
        return;
      }

      // Family Tree bypasses pending screen
      if (regResult.category == RegisteredCategory.familyTree || regResult.isKinshipOnly) {
        if (regResult.status == 'rejected') {
          Navigator.pushReplacementNamed(context, '/verification_pending');
        } else {
          Navigator.pushReplacementNamed(context, '/family_tree');
        }
        return;
      }

      final status = regResult.status;
      if (status == 'pending' || status == 'rejected') {
        debugPrint('[GuestScreen] User status is $status. Redirecting to /verification_pending...');
        Navigator.pushReplacementNamed(context, '/verification_pending');
        return;
      } else if (status == 'approved') {
        debugPrint('[GuestScreen] User status is approved. Redirecting to /home...');
        Navigator.pushReplacementNamed(context, '/home');
        return;
      }

      if (mounted) {
        setState(() {
          _isPendingApproval = false;
        });
      }
    } catch (e) {
      debugPrint('[GuestScreen] Error in _checkPendingStatus: $e');
    }
  }

  Future<void> _checkMaintenance() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('maintenance_mode')
          .get();
      if (doc.exists && (doc.data()?['config_value'] == 'true' || doc.data()?['value'] == true)) {
        final currentUser = FirebaseAuth.instance.currentUser;
        bool isAdmin = false;
        if (currentUser != null) {
          final email = currentUser.email?.toLowerCase();
          if (email == 'kuricha8@gmail.com') {
            isAdmin = true;
          } else {
            final adminDoc = await FirebaseFirestore.instance
                .collection('admin_users')
                .doc(currentUser.uid)
                .get();
            if (adminDoc.exists) isAdmin = true;
          }
        }

        if (!isAdmin && mounted) {
          setState(() {
            _isMaintenance = true;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _showRegistrationBottomSheet() async {
    final regResult = await RegistrationRouteHelper.checkUserRegistrationDetails();
    if (!mounted) return;

    if (regResult.category == RegisteredCategory.agent) {
      if (regResult.status == 'rejected') {
        Navigator.pushNamed(context, '/verification_pending');
      } else {
        Navigator.pushNamed(context, '/agent_dashboard');
      }
      return;
    }
    if (regResult.category == RegisteredCategory.familyTree || regResult.isKinshipOnly) {
      if (regResult.status == 'rejected') {
        Navigator.pushNamed(context, '/verification_pending');
      } else {
        Navigator.pushNamed(context, '/family_tree');
      }
      return;
    }

    final status = regResult.status;
    if (status == 'pending' || status == 'rejected' || _isPendingApproval) {
      Navigator.pushNamed(context, '/verification_pending');
      return;
    } else if (status == 'approved') {
      Navigator.pushNamed(context, '/home');
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) =>
          const GuestAuthBottomSheet(isSignUpMode: true, isMalayalam: true),
    );
  }

  Future<void> _openGuestSettings(BuildContext context) async {
    final isLockEnabled = await BiometricAuthService.instance.isAppLockEnabled();
    if (isLockEnabled) {
      final authenticated = await BiometricAuthService.instance.authenticate(
        localizedReason: 'തുടരാൻ ഫോൺ ലോക്ക് അല്ലെങ്കിൽ വിരലടയാളം ഉപയോഗിക്കുക',
      );
      if (!authenticated) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ആധികാരികത ഉറപ്പാക്കൽ പരാജയപ്പെട്ടു (Authentication failed).'),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          );
        }
        return;
      }
    }
    if (context.mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const GuestSettingsScreen(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isMaintenance) {
      return Scaffold(
        body: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          color: const Color(0xFF000080),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.build_circle_outlined,
                size: 80,
                color: Colors.amber,
              ),
              const SizedBox(height: 24),
              const Text(
                'അറ്റകുറ്റപ്പണി നടക്കുന്നു (Under Maintenance)',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'സിസ്റ്റം മെച്ചപ്പെടുത്തുന്നതിനായി ആപ്പ് താത്കാലികമായി നിർത്തിവെച്ചിരിക്കുന്നു. ദയവായി കുറച്ചു സമയം കഴിഞ്ഞ് വീണ്ടും ശ്രമിക്കുക.',
                style: TextStyle(color: Colors.white70, fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () => _checkMaintenance(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber,
                  foregroundColor: Colors.black,
                ),
                child: const Text('വീണ്ടും ശ്രമിക്കുക (Refresh)'),
              ),
            ],
          ),
        ),
      );
    }

    final pages = [
      GuestPublicHubFeedTab(
        onNavigateToChecker: () => setState(() => _selectedIndex = 1),
        onNavigateToFamilyTree: () {
          if (!FeatureToggleService.instance.isFamilyTreeEnabled) {
            FeatureToggleService.showComingSoon(
              context,
              featureName: 'കുടുംബമാല (Family Tree)',
            );
            return;
          }
          setState(() => _selectedIndex = 2);
        },
        isPendingApproval: _isPendingApproval,
      ),
      const MoietyCheckerScreen(isGuest: true),
      const FamilyRegistrationScreen(hideAppBar: true),
      const GuestDirectAdsTab(),
    ];

    final titles = [
      'പൊതു ഹബ്ബ് (Public Hub Feed)',
      'തറവാട് പൊരുത്തം (Moiety Checker)',
      'കുടുംബ വിവരങ്ങൾ ചേർക്കാം (Family Tree)',
      'പരസ്യങ്ങൾ & ഓഫറുകൾ (Direct Ads)',
    ];

    DateTime? lastBackPressTime;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
          return;
        }

        final now = DateTime.now();
        if (lastBackPressTime == null ||
            now.difference(lastBackPressTime!) > const Duration(seconds: 2)) {
          lastBackPressTime = now;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Press back again to exit Kurichiyar Matrimony'),
              duration: Duration(seconds: 2),
              backgroundColor: Color(0xFF000080),
            ),
          );
          return;
        }
        SystemNavigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              titles[_selectedIndex],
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
              tooltip: 'ക്രമീകരണങ്ങൾ (Settings)',
              onPressed: () => _openGuestSettings(context),
            ),
            IconButton(
              icon: const Icon(Icons.person_add_alt_1, color: Colors.amber),
              tooltip: 'Register',
              onPressed: _showRegistrationBottomSheet,
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: IndexedStack(index: _selectedIndex, children: pages),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: (index) {
            if (index == 2 && !FeatureToggleService.instance.isFamilyTreeEnabled) {
              FeatureToggleService.showComingSoon(
                context,
                featureName: 'കുടുംബമാല (Family Tree)',
              );
              return;
            }
            setState(() => _selectedIndex = index);
          },
          selectedItemColor: const Color(0xFF000080),
          unselectedItemColor: const Color(0xFF718096),
          type: BottomNavigationBarType.fixed,
          iconSize: 22,
          selectedFontSize: 11,
          unselectedFontSize: 10,
          showUnselectedLabels: true,
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 11,
            letterSpacing: -0.2,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 10,
            letterSpacing: -0.2,
          ),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.hub_outlined),
              activeIcon: Icon(Icons.hub),
              label: 'Public Hub',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.favorite_border),
              activeIcon: Icon(Icons.favorite),
              label: 'Checker',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.account_tree_outlined),
              activeIcon: Icon(Icons.account_tree),
              label: 'Family Tree',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.campaign_outlined),
              activeIcon: Icon(Icons.campaign),
              label: 'Direct Ads',
            ),
          ],
        ),
      ),
    );
  }
}

class GuestClanFeedPreviewTab extends StatelessWidget {
  const GuestClanFeedPreviewTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const GuestPublicHubFeedTab();
  }
}

class GuestPreviewFeedTab extends StatelessWidget {
  const GuestPreviewFeedTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const GuestPublicHubFeedTab();
  }
}

// Global Aliases matching the Guest Navigation Bar tabs
typedef PublicHubPage = GuestPublicHubFeedTab;
typedef MoietyCheckerPage = MoietyCheckerScreen;
typedef FamilyTreePage = FamilyRegistrationScreen;
typedef DirectAdsPage = GuestDirectAdsTab;

