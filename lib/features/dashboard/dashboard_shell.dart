import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'dart:io';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../core/utils/mock_data.dart';
import '../../core/utils/photo_helper.dart';
import 'home_tab.dart';
import '../chat/chat_tab.dart';
import 'profile_tab.dart';
import '../moiety_checker/checker_screen.dart';
import '../clan_feed/clan_feed_tab.dart';
import '../../core/services/call_service.dart';

import '../dashboard/edit_profile_sheet.dart';
import '../../core/widgets/notification_bell_icon.dart';
import '../registration/force_photo_upload_screen.dart';
import '../subscriptions/subscription_page.dart';
import '../notifications/notification_center_screen.dart';
import '../../core/utils/email_helper.dart';
import '../../core/models/models.dart';
import '../../core/services/notification_manager.dart';
import '../support/user_support_chat_screen.dart';
import '../../core/services/notifications_unread_service.dart';
import '../../core/services/support_unread_service.dart';
import '../settings/settings_page.dart';
import '../../core/services/biometric_auth_service.dart';

import '../../core/widgets/birthday_overlay.dart';
import '../cart/my_cart_page.dart';
import '../visitors/profile_visitors_page.dart';
import '../../core/widgets/ad_banner_widget.dart';
import '../../core/widgets/coin_flip_logo.dart';
import '../../core/services/in_app_update_service.dart';
import '../../core/services/update_checker.dart';
import '../../core/services/update_helper.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import '../matching/matches_page.dart';
import '../../core/services/predictive_cache_service.dart';
import '../family_tree/family_tree.dart';
import '../../core/services/registration_route_helper.dart';

class DashboardShell extends StatefulWidget {
  const DashboardShell({super.key});
  @override
  State<DashboardShell> createState() => _DashboardShellState();
}

class _DashboardShellState extends State<DashboardShell> {
  int _currentIndex = 0;
  StreamSubscription? _matchSub;
  DateTime? _lastBackPressTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Strict Architecture Separation: Prevent Kinship-Only Users from accessing Matrimony Feed
      final regResult = await RegistrationRouteHelper.checkUserRegistrationDetails();
      if (regResult.isKinshipOnly || regResult.category == RegisteredCategory.familyTree) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('കുടുംബവൃക്ഷ ഉപയോക്താക്കൾക്ക് മാട്രിമോണി സേവനങ്ങൾ ലഭ്യമല്ല. കുടുംബവൃക്ഷത്തിലേക്ക് മാറ്റുന്നു.'),
              backgroundColor: Color(0xFF000080),
              duration: Duration(seconds: 3),
            ),
          );
          Navigator.of(context).pushReplacementNamed('/family_tree');
        }
        return;
      }

      // Strict Security Rule: Strict Admin Approval Enforcement for Main App Access
      if (regResult.isRegistered && !regResult.isAdmin && !regResult.isApproved) {
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/verification_pending');
        }
        return;
      }
      _checkBirthday();
      _initMatchListener();
      _initIncomingCallListener();
      PredictiveCacheService.instance.prewarmApp(context);
      // Init support unread badge
      final me = MockData().currentUser;
      if (me != null) {
        final hasPhoto =
            me.photoUrl.isNotEmpty &&
            me.photoUrl != 'assets/images/default_avatar.png';
        if (!hasPhoto &&
            me.role != 'admin' &&
            me.role != 'super_admin' &&
            me.role != 'guest') {
          if (mounted) {
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(
                builder: (context) => ForcePhotoUploadScreen(profile: me),
              ),
              (route) => false,
            );
          }
          return;
        }
        SupportUnreadService.instance.init(me.id);
        NotificationsUnreadService.instance.init(me.id);
        if (Firebase.apps.isNotEmpty) {
          // FORCE FCM TOKEN SAVE
          debugPrint('critical_log: FORCING FCM TOKEN SAVE ON APP LOAD...');
          await NotificationManager.instance.registerFCMToken(me.id);
        }
      }

      // AUTOMATIC REAL FCM TOKEN FETCH WITH EXACT DIAGNOSTICS LOGGING (Mobile only)
      if (!kIsWeb && Firebase.apps.isNotEmpty) {
        try {
          debugPrint('--- initiating real fcm token fetch ---');
          debugPrint('Firebase Apps Count: ${Firebase.apps.length}');

          NotificationSettings settings = await FirebaseMessaging.instance
              .requestPermission(alert: true, badge: true, sound: true);
          debugPrint('fcm Authorization Status: ${settings.authorizationStatus}');

          if (defaultTargetPlatform == TargetPlatform.iOS) {
            try {
              final apnsToken = await FirebaseMessaging.instance.getAPNSToken();
              debugPrint('fcm APNS Status: $apnsToken');
            } catch (_) {}
          }

          String? rawToken;
          for (int retry = 0; retry < 3; retry++) {
            try {
              rawToken = await FirebaseMessaging.instance.getToken();
              if (rawToken != null && rawToken.isNotEmpty) break;
            } catch (tErr) {
              debugPrint('fcm token fetch retry ${retry + 1} failed: $tErr');
            }
            await Future.delayed(Duration(seconds: retry + 1));
          }

          if (rawToken != null) {
            debugPrint('========================================');
            debugPrint('success_real_fcm_token:');
            debugPrint(rawToken);
            debugPrint('========================================');
          } else {
            debugPrint(
              ' fcreturned null token. check google play services & google-services.json',
            );
          }
        } catch (e, stackTrace) {
          debugPrint(' criticalcm exception: $e');
          debugPrint('stack trace: $stackTrace');
        }
      }
    });
  }

  void _initMatchListener() {
    final me = MockData().currentUser;
    if (me == null) return;

    try {
      _matchSub?.cancel();
      _matchSub = FirebaseFirestore.instance
          .collection('profile_matches')
          .where('receiver_id', isEqualTo: me.id)
          .snapshots()
          .listen((snap) {
            for (final change in snap.docChanges) {
              if (change.type == DocumentChangeType.added) {
                final data = change.doc.data();
                if (data != null && data['status'] == 'LIKED') {
                  HapticFeedback.heavyImpact();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          '🎉 പുതിയ പൊരുത്തം ലഭിച്ചു! (New Mutual Match!)',
                        ),
                      ),
                    );
                  }
                }
              }
            }
          });
    } catch (_) {}
  }

  void _initIncomingCallListener() {
    try {
      final userId =
          FirebaseAuth.instance.currentUser?.uid ??
          MockData().currentUser?.id;
      if (userId == null || userId.isEmpty) return;

      // Delegate global call listening and system ringing to CallService singleton
      CallService.instance.listenForIncomingCalls(userId);
    } catch (e) {
      debugPrint('Incoming call listener notice: $e');
    }
  }

  @override
  void dispose() {
    _matchSub?.cancel();
    if (Firebase.apps.isNotEmpty) {
      CallService.instance.stopListeningForIncomingCalls();
    }
    super.dispose();
  }

  void _showMatchesInterstitial(int targetIndex) async {
    final me = MockData().currentUser;
    if (kIsWeb || (me != null && me.isPremium)) {
      setState(() => _currentIndex = targetIndex);
      return;
    }

    InterstitialAd.load(
      adUnitId:
          'ca-app-pub-3940256099942544/1033173712', // Test Interstitial ID
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          ad.show();
          setState(() => _currentIndex = targetIndex);
        },
        onAdFailedToLoad: (err) {
          debugPrint('Matches Interstitial failed: $err');
          setState(() => _currentIndex = targetIndex);
        },
      ),
    );
  }

  void _checkBirthday() async {
    final me = MockData().currentUser, now = DateTime.now();
    if (me?.dob == null ||
        me!.dob!.month != now.month ||
        me.dob!.day != now.day)
  { return; }
    final prefs = await SharedPreferences.getInstance(),
        key = 'hasShownBirthdayOverlay_${now.year}';
    if (!(prefs.getBool(key) ?? false)) {
      await prefs.setBool(key, true);
      if (mounted) {
        showDialog(
          context: context,
          useSafeArea: false,
          barrierDismissible: false,
          builder: (ctx) => BirthdayOverlay(
            profilePhotoUrl: me.photoUrl,
            onClose: () => Navigator.pop(ctx),
          ),
        );
      }
    }
  }

  Future<void> _openSettings(BuildContext context) async {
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
    if (mounted) {
      setState(() => _currentIndex = 4);
    }
  }

  bool get isAdmin => MockData().currentUser?.role == 'admin';

  @override
  Widget build(BuildContext context) {
    // അഡ്മിൻ അപ്രൂവൽ നോക്കാതെ നേരിട്ട് മെയിൻ ഡാഷ്‌ബോർഡിലേക്ക് പ്രവേശിക്കുന്നു
    return _buildFullDashboard(context);
  }

  Widget _buildFullDashboard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final titles = [
      'Kurichiyar Matrimony',
      'കുടുംബവൃക്ഷം (Family Tree)',
      l10n?.matches ?? 'Matches',
      l10n?.chat ?? 'Inbox Messages',
      l10n?.settings ?? 'Settings',
    ];

    return ListenableBuilder(
      listenable: MockData(),
      builder: (context, _) {
        final u = MockData().currentUser;
        if (u == null) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFF000080)),
            ),
          );
        }

        final tabs = [
          HomeTab(
            currentUser: u,
            onNavigateToChat: () => setState(() => _currentIndex = 3),
          ),
          RealtimeFamilyTreeScreen(
            currentUserId: u.id,
            showAppBar: false,
          ),
          const MatchesScreen(showAppBar: false),
          const ChatTab(),
          const SettingsPage(showAppBar: false),
        ];

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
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
                const SnackBar(
                  content: Text('Press back again to exit'),
                  duration: Duration(seconds: 2),
                ),
              );
              return;
            }
            SystemNavigator.pop();
          },
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            appBar: AppBar(
              title: Row(
                children: [
                  const CoinFlipLogoWidget(size: 32),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      titles[_currentIndex],
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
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
                  builder: (context, unreadCount, _) {
                    return Badge(
                      isLabelVisible: unreadCount > 0,
                      label: Text(
                        unreadCount > 99 ? '99+' : '$unreadCount',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                        ),
                      ),
                      backgroundColor: Colors.red,
                      child: IconButton(
                        icon: const Icon(Icons.support_agent),
                        tooltip: l10n?.helpAndSupport ?? 'Help & Support',
                        onPressed: () {
                          final currentUserId =
                              FirebaseAuth.instance.currentUser?.uid ??
                              MockData().currentUser?.id ??
                              '';
                          final currentUserName =
                              MockData().currentUser?.name ?? 'User';
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => UserSupportChatScreen(
                                userId: currentUserId,
                                userName: currentUserName,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
                FutureBuilder<bool>(
                  future: UpdateChecker.checkForUpdate(),
                  builder: (context, snapshot) {
                    final hasUpdate = snapshot.data ?? false;
                    return Badge(
                      isLabelVisible: hasUpdate,
                      backgroundColor: Colors.blue,
                      smallSize: 9,
                      child: IconButton(
                        icon: const Icon(Icons.settings_outlined),
                        onPressed: () => _openSettings(context),
                      ),
                    );
                  },
                ),
              ],
            ),
            drawer: _buildDrawer(context, u),
            body: Column(
              children: [
                const AdBannerWidget(),
                Expanded(
                  child: IndexedStack(index: _currentIndex, children: tabs),
                ),
                const AdBannerWidget(),
              ],
            ),
            bottomNavigationBar: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: BottomNavigationBar(
                  currentIndex: _currentIndex,
                  onTap: (i) async {
                    if (i == 2) {
                      _showMatchesInterstitial(i);
                    } else if (i == 4) {
                      await _openSettings(context);
                    } else {
                      setState(() => _currentIndex = i);
                    }
                  },
                  type: BottomNavigationBarType.fixed,
                  backgroundColor: Colors.white,
                  selectedItemColor: const Color(0xFF000080),
                  unselectedItemColor: const Color(0xFF718096),
                  iconSize: 22,
                  selectedFontSize: 11,
                  unselectedFontSize: 10,
                  showUnselectedLabels: true,
                  selectedLabelStyle: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    letterSpacing: -0.2,
                    height: 1.3,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 10,
                    letterSpacing: -0.2,
                    height: 1.3,
                  ),
                  items: [
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.home_outlined),
                      activeIcon: const Icon(Icons.home),
                      label: l10n?.home ?? 'Home',
                    ),
                    const BottomNavigationBarItem(
                      icon: Icon(Icons.account_tree_outlined),
                      activeIcon: Icon(Icons.account_tree),
                      label: 'Family Tree',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.favorite_border),
                      activeIcon: const Icon(Icons.favorite),
                      label: l10n?.matches ?? 'Matches',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.chat_bubble_outline),
                      activeIcon: const Icon(Icons.chat),
                      label: l10n?.chat ?? 'Chat',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.settings_outlined),
                      activeIcon: const Icon(Icons.settings),
                      label: l10n?.settings ?? 'Settings',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDrawer(BuildContext context, UserProfile u) {
    final String email = getSafeEmail(u.email);
    String displaySubtitle = '';

    if (email.isNotEmpty) {
      displaySubtitle = email;
    } else {
      String extractedPhone = '';
      if (email.contains('@auth.kurichiyar.com')) {
        extractedPhone = email.split('@').first.replaceAll(RegExp(r'\D'), '');
      }
      if (extractedPhone.isEmpty &&
          u.guardianPhone != null &&
          u.guardianPhone!.trim().isNotEmpty) {
        extractedPhone = u.guardianPhone!.trim();
      }
      if (extractedPhone.isEmpty &&
          u.publicDisplayNumber != null &&
          u.publicDisplayNumber!.trim().isNotEmpty) {
        extractedPhone = u.publicDisplayNumber!.trim();
      }

      if (extractedPhone.isNotEmpty) {
        displaySubtitle = extractedPhone.startsWith('+91')
            ? extractedPhone
            : '+91 $extractedPhone';
      } else {
        displaySubtitle =
            'KM-${u.id.length >= 6 ? u.id.substring(0, 6).toUpperCase() : u.id.toUpperCase()}';
      }
    }

    return Drawer(
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(color: Color(0xFF000080)),
            accountName: Text(
              u.name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            accountEmail: Text(displaySubtitle),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white,
              backgroundImage:
                  (u.photoUrl.startsWith('http')
                          ? NetworkImage(u.photoUrl)
                          : File(u.photoUrl).existsSync()
                          ? FileImage(File(u.photoUrl))
                          : const AssetImage(
                              'assets/images/default_avatar.png',
                            ))
                      as ImageProvider,
            ),
          ),
          _item(
            Icons.person_outline,
            'എന്റെ പ്രൊഫൈൽ (My Profile)',
            Colors.indigo,
            () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(
                      title: const Text('My Profile'),
                      backgroundColor: const Color(0xFF000080),
                      foregroundColor: Colors.white,
                    ),
                    body: ProfileTab(
                      onLoggedOut: () async {
                        await FirebaseAuth.instance.signOut();
                        await MockData().logout();
                      },
                    ),
                  ),
                ),
              );
            },
          ),
          const Divider(),
          _item(
            Icons.notifications,
            'My Alerts & Notifications',
            Colors.blue,
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationCenterScreen()),
            ),
          ),
          const Divider(),
          _item(
            Icons.account_tree_outlined,
            'കുടുംബവൃക്ഷം (Family Tree)',
            Colors.green.shade700,
            () {
              Navigator.pop(context);
              setState(() => _currentIndex = 1);
            },
          ),
          _item(
            Icons.compare_arrows,
            'ഗോത്ര പൊരുത്തം (Moiety Checker)',
            Colors.teal,
            () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(
                      title: const Text('ഗോത്ര പൊരുത്തം (Moiety Checker)'),
                      backgroundColor: const Color(0xFF000080),
                      foregroundColor: Colors.white,
                    ),
                    body: const SingleChildScrollView(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 16.0,
                        ),
                        child: CheckerWidget(isGuest: false),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          _item(
            Icons.hub_outlined,
            'തറവാട് ഫീഡ് (Clan Feed)',
            Colors.deepOrange,
            () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(
                      title: const Text('തറവാട് ഫീഡ് (Clan Feed)'),
                      backgroundColor: const Color(0xFF000080),
                      foregroundColor: Colors.white,
                    ),
                    body: const ClanFeedTab(),
                  ),
                ),
              );
            },
          ),
          const Divider(),
          _item(
            Icons.workspace_premium,
            'Premium Packages',
            Colors.amber,
            () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SubscriptionPage(currentUser: u),
              ),
            ),
          ),
          const Divider(),
          _item(
            Icons.star,
            'My Shortlists',
            Colors.amber,
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MyCartPage()),
            ),
          ),
          _item(
            Icons.visibility,
            'Who Viewed My Profile',
            Colors.purple,
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileVisitorsPage()),
            ),
          ),
          const Divider(),
          _item(Icons.history_edu, 'Mutual Agreements', Colors.teal, () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (ctx) => EditProfileSheet(user: u),
            );
          }),

          const Divider(),
          ListTile(
            leading: const Icon(Icons.settings, color: Colors.grey),
            title: const Text(
              'സെറ്റിംഗ്സ് (Settings)',
              overflow: TextOverflow.ellipsis,
            ),
            trailing: FutureBuilder<bool>(
              future: UpdateChecker.checkForUpdate(),
              builder: (context, snapshot) {
                bool updateAvailable = snapshot.data ?? false;
                if (!updateAvailable) return const SizedBox.shrink();

                return FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.blue),
                        ),
                        child: const Text(
                          'New Update',
                          style: TextStyle(
                            color: Colors.blue,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // മധു പറഞ്ഞ നീല ലൈറ്റ് / ഡോട്ട് ഇൻഡിക്കേറ്റർ
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x662196F3),
                              blurRadius: 6,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            onTap: () {
              Navigator.pop(context);
              _openSettings(context);
            },
          ),
          const Spacer(),
          const Divider(),
          _item(Icons.logout, 'Logout', Colors.red, () {
            MockData().logout();
            Navigator.pushReplacementNamed(context, '/');
          }),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _item(IconData i, String t, Color c, VoidCallback onTap) => ListTile(
    leading: Icon(i, color: c),
    title: Text(t, style: const TextStyle(fontWeight: FontWeight.bold)),
    onTap: () {
      Navigator.pop(context);
      onTap();
    },
  );

  Widget buildStatusList(List<dynamic> statusList) {
    if (statusList.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Text(
            'സ്റ്റാറ്റസുകൾ ലഭ്യമല്ല',
            style: TextStyle(color: Colors.black54),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: statusList.length,
      itemBuilder: (context, index) {
        final item = statusList[index];

        // ക്രാഷ് ആവാതിരിക്കാൻ കാർഡിനെ സുരക്ഷിതമാക്കുന്നു
        try {
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.amber.shade100,
                child: const Icon(Icons.person, color: Colors.amber),
              ),
              title: Text(
                item['title'] ??
                    item['name'] ??
                    item['sender_name'] ??
                    'Status',
              ),
              subtitle: Text(item['created_at']?.toString() ?? ''),
            ),
          );
        } catch (e) {
          return const SizedBox.shrink(); // ഏതെങ്കിലും കാർഡിൽ തെറ്റുണ്ടെങ്കിൽ ആപ്പ് വൈറ്റ് ആവാതെ ഒഴിവാക്കും
        }
      },
    );
  }
}
