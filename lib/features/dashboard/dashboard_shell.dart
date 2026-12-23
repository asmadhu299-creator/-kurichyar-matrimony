import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/backend/canonical_identity.dart';
import '../../core/models/models.dart';
import '../../core/models/user_profile.dart';
import '../../core/services/call_service.dart';
import '../../core/services/locked_profile_persistence_service.dart';
import '../../core/services/main_screen_access_guard.dart';
import '../../core/services/network_error_classifier.dart';
import '../../core/services/session_identity_guard.dart';
import '../../core/utils/mock_data.dart';
import '../../core/localization/app_strings.dart';
import '../../main.dart' show KurichiyarMatrimonyApp;
import '../../core/widgets/ad_banner_widget.dart';
import '../chat/chat_tab.dart';
import '../matching/matches_page.dart';
import '../settings/settings_page.dart';
import 'home_tab.dart';
import 'profile_tab.dart';
import 'services/dashboard_approval_watcher.dart';
import 'services/dashboard_matches_helper.dart';
import 'services/dashboard_startup_helper.dart';
import 'services/drawer_profile_cache.dart';
import 'widgets/dashboard_app_bar.dart';
import 'widgets/dashboard_bottom_nav.dart';
import 'widgets/dashboard_drawer.dart';

class DashboardShell extends StatefulWidget {
  final String? verifiedEmailUid;
  final Map<String, dynamic>? initialProfile;

  const DashboardShell({
    super.key,
    this.verifiedEmailUid,
    this.initialProfile,
  });

  @override
  State<DashboardShell> createState() => _DashboardShellState();
}

class _DashboardShellState extends State<DashboardShell>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  StreamSubscription? _matchSub;
  final DashboardApprovalWatcher _approvalWatcher = DashboardApprovalWatcher();
  DateTime? _lastBackPressTime;
  bool _wasBackgrounded = false;
  bool _isRecoveringProfile = false;
  bool _gateVerified = false;
  bool _isEvicting = false;
  UserProfile? _verifiedInitialProfile;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final fbUser =
        Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
    final canonicalOwner = CanonicalIdentity.resolveEmailUid(
      email: fbUser?.email,
      fallbackUid: widget.verifiedEmailUid ??
          MockData().currentUser?.id ??
          fbUser?.uid,
    );
    final initialUid = canonicalOwner.isNotEmpty
        ? canonicalOwner
        : ((widget.verifiedEmailUid ?? '').isNotEmpty
            ? widget.verifiedEmailUid!
            : (fbUser?.uid ?? ''));
    final hasVerifiedApproval =
        MainScreenAccessGuard.hasApprovedEmailUid(widget.verifiedEmailUid) ||
            MainScreenAccessGuard.hasRecentSessionVerification(initialUid);

    if (initialUid.isNotEmpty) {
      unawaited(DrawerProfileCache.instance.hydrateFromPrefs(initialUid));
    }
    if (widget.initialProfile != null &&
        hasVerifiedApproval) {
      try {
        final profile = UserProfile.fromMap(widget.initialProfile!);
        if (SessionIdentityGuard.profileMatchesIdentity(
          profile,
          uid: widget.verifiedEmailUid,
          email: fbUser?.email,
        )) {
          _verifiedInitialProfile = profile;
          MockData().registerUser(profile);
          unawaited(DrawerProfileCache.instance.updateFromProfile(profile));
        }
      } catch (_) {}
    }

    _gateVerified = KurichiyarMatrimonyApp.isTesting ||
        hasVerifiedApproval;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (!KurichiyarMatrimonyApp.isTesting && !hasVerifiedApproval) {
        final decision = await MainScreenAccessGuard.verifyAccess();
        if (!mounted) return;
        if (!decision.isAllowed) {
          if (!_isEvicting) {
            _isEvicting = true;
            await MainScreenAccessGuard.redirectForDecision(
              context,
              decision.status,
            );
          }
          return;
        }
      }
      await DashboardStartupHelper.runStartupChecks(context);
      if (!mounted ||
          _isEvicting ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      await _recoverUserIfMissing();
      if (!mounted || _isEvicting) return;
      final activeProfile = MockData().currentUser ?? _verifiedInitialProfile;
      if (activeProfile != null) {
        unawaited(
          DrawerProfileCache.instance.updateFromProfile(
            activeProfile,
            context: context,
          ),
        );
      }
      final uid = MockData().currentUser?.id ?? initialUid;
      await _approvalWatcher.startListening(context, uid);
      if (!mounted ||
          _isEvicting ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      if (!_gateVerified) {
        setState(() => _gateVerified = true);
      }
      _matchSub ??= DashboardStartupHelper.attachMatchListener(context);
      DashboardStartupHelper.startIncomingCalls();
    });
  }

  Future<void> _reverifyOnResume() async {
    if (!mounted || _isEvicting) return;
    if (!KurichiyarMatrimonyApp.isTesting) {
      final decision = await MainScreenAccessGuard.verifyAccess();
      if (!mounted) return;
      if (!decision.isAllowed) {
        _isEvicting = true;
        await MainScreenAccessGuard.redirectForDecision(
          context,
          decision.status,
        );
        return;
      }
    }
    await _recoverUserIfMissing();
    if (!mounted || _isEvicting) return;
    final uid = MockData().currentUser?.id;
    unawaited(_approvalWatcher.startListening(context, uid));
    DashboardStartupHelper.startIncomingCalls();
  }

  Future<void> _recoverUserIfMissing() async {
    if (MockData().currentUser != null || _isRecoveringProfile) return;
    _isRecoveringProfile = true;
    try {
      final fbUser =
          Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
      final targetUid = (widget.verifiedEmailUid ?? '').isNotEmpty
          ? widget.verifiedEmailUid!
          : CanonicalIdentity.resolveEmailUid(
              email: fbUser?.email,
              fallbackUid: fbUser?.uid,
            );

      await MockData().refreshCurrentUserProfile().timeout(
            const Duration(seconds: 3),
            onTimeout: () {},
          );
      if (MockData().currentUser == null) {
        final prefs = await SharedPreferences.getInstance();
        final ownerUid = targetUid.isNotEmpty
            ? targetUid
            : NetworkErrorClassifier.resolveCachedOwnerUid(
                prefs,
                fbUser: fbUser,
              );
        if (ownerUid.isNotEmpty) {
          final locked =
              await LockedProfilePersistenceService.getLockedProfile(
            ownerUid,
          );
          if (locked != null) {
            MockData().registerUser(locked);
          }
        }
      }
    } catch (_) {
    } finally {
      _isRecoveringProfile = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasBackgrounded = true;
      return;
    }
    if (state == AppLifecycleState.resumed && _wasBackgrounded && mounted) {
      _wasBackgrounded = false;
      unawaited(_reverifyOnResume());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _approvalWatcher.dispose();
    _matchSub?.cancel();
    if (Firebase.apps.isNotEmpty) {
      CallService.instance.stopListeningForIncomingCalls();
    }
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
    if (!_gateVerified) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF000080)),
          ),
        ),
      );
    }
    final titles = [
      AppStrings.of(context, 'appTitle'),
      AppStrings.of(context, 'tabMatches'),
      AppStrings.of(context, 'tabChats'),
      AppStrings.of(context, 'myProfile'),
    ];
    return ListenableBuilder(
      listenable: MockData(),
      builder: (_, __) {
        final u = MockData().currentUser ?? _verifiedInitialProfile;
        if (u == null) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final tabs = [
          HomeTab(
              currentUser: u,
              onNavigateToChat: () => setState(() => _currentIndex = 2)),
          const MatchesScreen(showAppBar: false),
          const ChatTab(),
          ProfileTab(onLoggedOut: () async {
            await FirebaseAuth.instance.signOut();
            await MockData().logout();
            if (context.mounted) {
              Navigator.pushNamedAndRemoveUntil(
                  context, '/guest', (_) => false);
            }
          }),
        ];
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) {
              return;
            }
            if (_currentIndex != 0) {
              setState(() => _currentIndex = 0);
              return;
            }
            final now = DateTime.now();
            if (_lastBackPressTime == null ||
                now.difference(_lastBackPressTime!) >
                    const Duration(seconds: 2)) {
              _lastBackPressTime = now;
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(AppStrings.of(context, 'exitHint'))));
              return;
            }
            SystemNavigator.pop();
          },
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            appBar: DashboardAppBar(
                title: titles[_currentIndex], onOpenSettings: _openSettings),
            drawer: DashboardDrawer(user: u, onOpenSettings: _openSettings),
            body: Column(children: [
              const AdBannerWidget(key: ValueKey('home-top-banner')),
              Expanded(
                  child: IndexedStack(index: _currentIndex, children: tabs)),
              const AdBannerWidget(key: ValueKey('home-bottom-banner'))
            ]),
            bottomNavigationBar: DashboardBottomNav(
              currentTabIndex: _currentIndex,
              onSelectTab: (i) => setState(() => _currentIndex = i),
              onSelectMatches: () => openMatchesWithInterstitial(() {
                if (mounted) setState(() => _currentIndex = 1);
              }),
            ),
          ),
        );
      },
    );
  }
}
