import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/services/call_service.dart';
import '../../core/utils/mock_data.dart';
import '../../core/widgets/ad_banner_widget.dart';
import '../../l10n/app_localizations.dart';
import '../chat/chat_tab.dart';
import '../matching/matches_page.dart';
import '../registration/widgets/verification_pending_screen.dart';
import '../settings/settings_page.dart';
import 'home_tab.dart';
import 'profile_tab.dart';
import 'services/dashboard_approval_watcher.dart';
import 'services/dashboard_matches_helper.dart';
import 'services/dashboard_startup_helper.dart';
import 'widgets/dashboard_app_bar.dart';
import 'widgets/dashboard_bottom_nav.dart';
import 'widgets/dashboard_drawer.dart';

class DashboardShell extends StatefulWidget {
  const DashboardShell({super.key});
  @override
  State<DashboardShell> createState() => _DashboardShellState();
}

class _DashboardShellState extends State<DashboardShell> {
  int _currentIndex = 0;
  StreamSubscription? _matchSub;
  final DashboardApprovalWatcher _approvalWatcher = DashboardApprovalWatcher();
  DateTime? _lastBackPressTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await DashboardStartupHelper.runStartupChecks(context);
      if (!mounted) return;
      final uid = MockData().currentUser?.id;
      unawaited(_approvalWatcher.startListening(context, uid));
      _matchSub = DashboardStartupHelper.attachMatchListener(context);
      DashboardStartupHelper.startIncomingCalls();
    });
  }

  @override
  void dispose() {
    _approvalWatcher.dispose();
    _matchSub?.cancel();
    if (Firebase.apps.isNotEmpty) CallService.instance.stopListeningForIncomingCalls();
    super.dispose();
  }

  Future<void> _openSettings() async {
    if (await DashboardStartupHelper.authenticateSettings(context) && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const SettingsPage(showAppBar: true)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final titles = [
      'Kurichiyar Matrimony',
      l10n?.matches ?? 'Matches',
      l10n?.chat ?? 'Inbox',
      'എന്റെ പ്രൊഫൈൽ',
    ];
    return ListenableBuilder(
      listenable: MockData(),
      builder: (_, _) {
        final u = MockData().currentUser;
        if (u == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (!u.isAdmin && !u.isApproved) {
          return const VerificationPendingScreen();
        }
        final tabs = [
          HomeTab(currentUser: u, onNavigateToChat: () => setState(() => _currentIndex = 2)),
          const MatchesScreen(showAppBar: false),
          const ChatTab(),
          ProfileTab(onLoggedOut: () async {
            await FirebaseAuth.instance.signOut();
            await MockData().logout();
            if (context.mounted) Navigator.pushNamedAndRemoveUntil(context, '/guest', (_) => false);
          }),
        ];
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_currentIndex != 0) { setState(() => _currentIndex = 0); return; }
            final now = DateTime.now();
            if (_lastBackPressTime == null || now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
              _lastBackPressTime = now;
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Press back again to exit')));
              return;
            }
            SystemNavigator.pop();
          },
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            appBar: DashboardAppBar(title: titles[_currentIndex], onOpenSettings: _openSettings),
            drawer: DashboardDrawer(user: u, onOpenSettings: _openSettings),
            body: Column(children: [const AdBannerWidget(), Expanded(child: IndexedStack(index: _currentIndex, children: tabs)), const AdBannerWidget()]),
            bottomNavigationBar: DashboardBottomNav(
              currentTabIndex: _currentIndex,
              onSelectTab: (i) => setState(() => _currentIndex = i),
              onSelectMatches: () => openMatchesWithInterstitial(() { if (mounted) setState(() => _currentIndex = 1); }),
            ),
          ),
        );
      },
    );
  }
}
