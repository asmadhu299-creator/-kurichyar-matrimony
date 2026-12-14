import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:kurichiyar_matrimony/core/widgets/ad_banner_widget.dart';
import 'package:kurichiyar_matrimony/core/widgets/native_ad_card.dart';
import 'package:kurichiyar_matrimony/core/services/notification_manager.dart';
import 'package:kurichiyar_matrimony/core/services/registration_route_helper.dart';
import 'package:kurichiyar_matrimony/core/services/feature_toggle_service.dart';
import 'package:kurichiyar_matrimony/core/services/approval_audio_notification_service.dart';
import 'package:kurichiyar_matrimony/core/services/firebase_auth_service.dart';
import 'package:kurichiyar_matrimony/core/services/profile_email_lookup_helper.dart';
import 'package:kurichiyar_matrimony/core/services/support_contact_service.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/features/registration/services/pending_status_watcher.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/post_registration_platform_prompt_card.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/waiting_consent_notice_card.dart';

typedef PendingApprovalScreen = VerificationPendingScreen;

class VerificationPendingScreen extends StatefulWidget {
  const VerificationPendingScreen({super.key});

  @override
  State<VerificationPendingScreen> createState() =>
      _VerificationPendingScreenState();
}

class _VerificationPendingScreenState extends State<VerificationPendingScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  bool _isLoading = false;
  bool _isCheckingStatus = false;
  bool _hasRedirected = false;
  String? _currentUserId;

  StreamSubscription<DocumentSnapshot>? _firestoreUsersSub;
  StreamSubscription<DocumentSnapshot>? _firestoreProfilesSub;
  StreamSubscription<DocumentSnapshot>? _firestoreFtSub;
  Timer? _fallbackPollingTimer;
  final PendingStatusWatcher _statusWatcher = PendingStatusWatcher();
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.94, end: 1.06).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Immediate synchronous resolution of current user if already signed in
    if (Firebase.apps.isNotEmpty) {
      final fbUid = FirebaseAuth.instance.currentUser?.uid;
      if (fbUid != null && fbUid.isNotEmpty) {
        _currentUserId = fbUid;
      }
    }

    // CRITICAL SECURITY: Real-time listener checks Firestore for admin approval.
    // Unapproved users are strictly kept on this pending screen until approval is granted.
    _initializeRealtimeListener();

    // Safeguard: Ensure loading indicator is never stuck indefinitely
    Timer(const Duration(milliseconds: 800), () {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !_hasRedirected) {
      _silentResumeCheck();
    }
  }

  Future<void> _silentResumeCheck() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final regResult = await RegistrationRouteHelper.checkUserRegistrationDetails(user)
          .timeout(const Duration(seconds: 3));
      if (!mounted || _hasRedirected) return;
      if (regResult.isApproved) {
        _navigateToHome();
      }
    } catch (e) {
      debugPrint('[VerificationPendingScreen] Silent resume check notice: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _statusWatcher.dispose();
    _firestoreFtSub?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  /// Resolves the authenticated user ID across Firebase Auth and local cache
  Future<String?> _resolveUserId() async {
    // 1. Firebase Auth UID
    if (Firebase.apps.isNotEmpty) {
      try {
        final fbUid = FirebaseAuth.instance.currentUser?.uid;
        if (fbUid != null && fbUid.isNotEmpty) return fbUid;
      } catch (_) {}
    }

    // 2. SharedPreferences cached IDs
    final prefs = await SharedPreferences.getInstance();
    final cachedId = prefs.getString('pending_user_id') ??
        prefs.getString('auth_user_id') ??
        prefs.getString('user_id') ??
        prefs.getString('uid');
    if (cachedId != null && cachedId.isNotEmpty) return cachedId;

    // 3. Auto sign-in fallback if credentials exist in prefs (bounded by 3s timeout)
    final email = prefs.getString('pending_user_email');
    final password = prefs.getString('pending_user_password');
    if (Firebase.apps.isNotEmpty &&
        email != null &&
        password != null &&
        email.isNotEmpty &&
        password.isNotEmpty) {
      try {
        final cred = await FirebaseAuthService.instance
            .signInWithEmailOrPhoneAndPassword(
              emailOrPhone: email,
              password: password,
            )
            .timeout(const Duration(seconds: 3));
        if (cred?.user != null) return cred!.user!.uid;
      } catch (e) {
        debugPrint('Auto sign-in fallback notice: $e');
      }
    }

    return null;
  }

  /// Evaluates whether the user document satisfies the approval condition
  bool _isDocumentApproved(Map<String, dynamic> data) =>
      ProfileEmailLookupHelper.isApprovedMap(data);

  bool _isDocumentDeleted(Map<String, dynamic> data) =>
      ProfileEmailLookupHelper.isDeletedMap(data);

  void _navigateToGuest() async {
    if (_hasRedirected) return;
    _hasRedirected = true;

    try { _pulseController.stop(); } catch (_) {}
    _statusWatcher.dispose();
    _firestoreFtSub?.cancel();
    _firestoreFtSub = null;

    await RegistrationRouteHelper.clearStaleSession();

    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/guest', (route) => false);
  }

  /// Triggers automatic transition to the Main Home Dashboard securely
  void _navigateToHome() async {
    if (_hasRedirected) return;
    _hasRedirected = true;

    try { _pulseController.stop(); } catch (_) {}
    _statusWatcher.dispose();
    _firestoreFtSub?.cancel();
    _firestoreFtSub = null;

    final uid = _currentUserId ?? FirebaseAuth.instance.currentUser?.uid;

    if (uid != null && uid.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('approval_status', 'approved');
        await prefs.setBool('is_approved', true);
        await prefs.setBool('isApproved', true);
        await prefs.setBool('is_verified', true);
        await prefs.setBool('registration_submitted', false);
        await RegistrationRouteHelper.persistWebSession(
          uid: uid,
          status: 'approved',
          isSubmitted: false,
        );
      } catch (e) {
        debugPrint('Persist web session error: $e');
      }

      try {
        MockData().adminApproveProfile(uid);
      } catch (_) {}
    }

    debugPrint('[VerificationPendingScreen] User approved! Navigating to /home in real-time...');

    try {
      final user = FirebaseAuth.instance.currentUser;
      final uid = user?.uid ?? _currentUserId ?? '';
      final email = ProfileEmailLookupHelper.normalizeEmail(user?.email);
      ApprovalAudioNotificationService.instance.playApprovalSuccessTuneOnce(uid: uid, email: email);
    } catch (e) {
      debugPrint('Approval audio trigger error: $e');
    }

    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
  }

  /// Sets up the direct real-time Firestore stream listener
  Future<void> _initializeRealtimeListener() async {
    if (Firebase.apps.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      final regResult = await RegistrationRouteHelper.checkUserRegistrationDetails(user)
          .timeout(const Duration(seconds: 4), onTimeout: () => const UserRegistrationResult(
                isRegistered: false, category: RegisteredCategory.none, status: 'unregistered'));
      if (!mounted) return;

      if (!regResult.isRegistered || regResult.isDeleted || regResult.status == 'unregistered' || regResult.status == 'deleted') {
        _navigateToGuest();
        return;
      }

      if (regResult.isApproved) {
        _navigateToHome();
        return;
      }

      final uid = await _resolveUserId();
      _currentUserId = uid;

      try {
        if (uid != null && uid.isNotEmpty) {
          await NotificationManager.instance.registerFCMToken(uid);
        }
      } catch (_) {}

      await _statusWatcher.start(
        uid: uid,
        onData: (data) {
          if (_isDocumentDeleted(data)) {
            _navigateToGuest();
          } else if (_isDocumentApproved(data)) {
            _navigateToHome();
          }
        },
        onApproved: _navigateToHome,
        onDeleted: _navigateToGuest,
      );
    } catch (e) {
      debugPrint('[VerificationPendingScreen] Listener init error: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// Manual refresh handler for user reassurance
  Future<void> _manualRefreshStatus() async {
    if (_isCheckingStatus) return;
    setState(() => _isCheckingStatus = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      final uid = _currentUserId ?? await _resolveUserId();
      final prefs = await SharedPreferences.getInstance();
      final email = user?.email ?? prefs.getString('pending_user_email') ?? prefs.getString('auth_user_email');

      bool approved = false;

      // 1. Comprehensive RegistrationRouteHelper check (checks UID & normalized email across all collections)
      final regResult = await RegistrationRouteHelper.checkUserRegistrationDetails(user)
          .timeout(const Duration(seconds: 3), onTimeout: () => const UserRegistrationResult(
                isRegistered: true, category: RegisteredCategory.matrimonial, status: 'pending'));
      if (regResult.isDeleted || !regResult.isRegistered) {
        if (mounted) _navigateToGuest();
        return;
      }
      if (regResult.isApproved ||
          regResult.status == 'approved' ||
          regResult.status == 'verified' ||
          regResult.status == 'live') {
        approved = true;
      }

      // 2. Direct fetch from Firestore 'users'
      if (!approved && uid != null && uid.isNotEmpty) {
        try {
          final doc = await FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .get(const GetOptions(source: Source.serverAndCache))
              .timeout(const Duration(seconds: 3));
          if (doc.exists && doc.data() != null && _isDocumentApproved(doc.data()!)) {
            approved = true;
          }
        } catch (e) {
          debugPrint('Manual check Firestore users: $e');
        }
      }

      // 3. Direct fetch from Firestore 'kurichiyar_profiles' by UID
      if (!approved && uid != null && uid.isNotEmpty) {
        try {
          final doc = await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(uid)
              .get(const GetOptions(source: Source.serverAndCache))
              .timeout(const Duration(seconds: 3));
          if (doc.exists && doc.data() != null && _isDocumentApproved(doc.data()!)) {
            approved = true;
          }
        } catch (e) {
          debugPrint('Manual check Firestore kurichiyar_profiles: $e');
        }
      }

      // 4. Direct fetch from Firestore by case-insensitive normalized email (doc ID & query)
      if (!approved && email != null && email.trim().isNotEmpty) {
        final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(email);

        for (final col in ProfileEmailLookupHelper.profileCollections) {
          if (approved) break;
          try {
            final doc = await FirebaseFirestore.instance
                .collection(col)
                .doc(cleanEmail)
                .get(const GetOptions(source: Source.serverAndCache))
                .timeout(const Duration(seconds: 3));
            if (doc.exists && doc.data() != null && _isDocumentApproved(doc.data()!)) {
              approved = true;
              break;
            }
          } catch (_) {}

          if (!approved) {
            try {
              final snap = await FirebaseFirestore.instance
                  .collection(col)
                  .where('email', isEqualTo: cleanEmail)
                  .limit(1)
                  .get(const GetOptions(source: Source.serverAndCache))
                  .timeout(const Duration(seconds: 3));
              if (snap.docs.isNotEmpty && _isDocumentApproved(snap.docs.first.data())) {
                approved = true;
                break;
              }
            } catch (_) {}
          }
        }

        if (!approved) {
          try {
            final doc = await FirebaseFirestore.instance
                .collection('email_lookup')
                .doc(cleanEmail)
                .get(const GetOptions(source: Source.server));
            if (doc.exists && doc.data() != null && _isDocumentApproved(doc.data()!)) {
              approved = true;
            }
          } catch (_) {}
        }
      }

      if (!mounted) return;

      if (approved) {
        _navigateToHome();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.hourglass_top_rounded, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Profile is still under review by Admin. It will open automatically once approved.',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFFE65100),
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error checking status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCheckingStatus = false);
      }
    }
  }

  Future<void> _contactAdminWhatsApp() async {
    final contact = SupportContactService.instance.current;
    final Uri url = contact.whatsAppUri(
      'ഹലോ അഡ്മിൻ, എന്റെ കുറിച്യർ മാട്രിമോണി പ്രൊഫൈൽ വെരിഫിക്കേഷൻ സ്റ്റാറ്റസ് അറിയാൻ ആഗ്രഹിക്കുന്നു.',
    );
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        final Uri telUrl = contact.telUri;
        if (await canLaunchUrl(telUrl)) {
          await launchUrl(telUrl);
        }
      }
    } catch (e) {
      debugPrint('Contact admin error: $e');
    }
  }

  Future<void> _logout() async {
    _firestoreUsersSub?.cancel();
    _firestoreProfilesSub?.cancel();
    _firestoreFtSub?.cancel();
    _fallbackPollingTimer?.cancel();
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    } catch (_) {}
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pushNamedAndRemoveUntil(context, '/guest', (route) => false);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF0F172A),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            tooltip: 'Back to Guest Page',
            onPressed: () {
              Navigator.pushNamedAndRemoveUntil(context, '/guest', (route) => false);
            },
          ),
          title: const Text(
            'Account Under Verification',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 17.5,
              letterSpacing: 0.2,
            ),
          ),
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
              tooltip: 'Logout',
              onPressed: _logout,
            ),
          ],
        ),
        // ── FIXED ADMOB BANNER AD AT BOTTOM ──
        bottomNavigationBar: SafeArea(
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: const AdBannerWidget(),
          ),
        ),
        body: SafeArea(
          child: Builder(
            builder: (context) {
              final fbUid = Firebase.apps.isNotEmpty
                  ? FirebaseAuth.instance.currentUser?.uid
                  : null;
              final effectiveUid = _currentUserId ?? fbUid;
              return StreamBuilder<DocumentSnapshot>(
                stream: (Firebase.apps.isNotEmpty &&
                        effectiveUid != null &&
                        effectiveUid.isNotEmpty)
                    ? FirebaseFirestore.instance
                        .collection('kurichiyar_profiles')
                        .doc(effectiveUid)
                        .snapshots()
                    : null,
                builder: (context, snapshot) {
              // 1. Cleanly handle null data and loading connection state:
              // Never block the user with an infinite blank white screen!
              final bool isStreamWaiting = snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData;

              // 2. Automatically trigger navigation the moment snapshot reflects isApproved == true or status == 'approved'
              if (snapshot.hasData && snapshot.data != null && snapshot.data!.exists) {
                final docData = snapshot.data!.data() as Map<String, dynamic>? ?? {};
                if (_isDocumentApproved(docData)) {
                  _navigateToHome();
                }
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if ((isStreamWaiting && _isLoading) || _isCheckingStatus)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8.0),
                        child: LinearProgressIndicator(
                          backgroundColor: Color(0xFFFFECB3),
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFE65100)),
                          minHeight: 3,
                        ),
                      ),
                    const SizedBox(height: 10),

                    // ── MODERN WAITING ANIMATION & STATUS CARD ──
                    _buildWaitingAnimationCard(),

                    const SizedBox(height: 16),

                    // ── DISMISSIBLE PLATFORM & FAMILY VERIFICATION CONSENT CARD ──
                    const WaitingConsentNoticeCard(),

                    const SizedBox(height: 16),

                    // ── WEB POST-REGISTRATION ANDROID APK / IPHONE NOTICE ──
                    const PostRegistrationPlatformPromptCard(),

                    const SizedBox(height: 20),

                    // ── CENTER SECTION: ADMOB NATIVE AD / AD CARD ──
                    _buildNativeAdSection(),

                    const SizedBox(height: 20),

                    // ── REFRESH STATUS BUTTON ──
                    _buildRefreshButton(),

                    const SizedBox(height: 16),

                    // ── FAMILY REGISTRATION BUTTON ──
                    _buildFamilyRegistrationPrompt(),

                    const SizedBox(height: 16),

                    // ── HELPDESK & DIRECT ADMIN CONTACT ──
                    _buildHelpdeskCard(),

                    const SizedBox(height: 14),

                    // ── GUEST EXPLORE MODE (BACK TO GUEST) ──
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pushNamedAndRemoveUntil(context, '/guest', (route) => false);
                      },
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        size: 18,
                        color: Color(0xFF4338CA),
                      ),
                      label: const Text(
                        'Back to Guest Page / Explore Home',
                        style: TextStyle(
                          color: Color(0xFF4338CA),
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),
                  ],
                ),
              );
            },
          );
        },
      ),
    ),
  ),
);
}

  /// Modern Verification Card with smooth pulse animation and clean typography
  Widget _buildWaitingAnimationCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Animated Pulsing Verification Avatar
          ScaleTransition(
            scale: _pulseAnimation,
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFFFF7ED),
                    Color(0xFFFFEDD5),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: const Color(0xFFFDBA74),
                  width: 2.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFEA580C).withValues(alpha: 0.15),
                    blurRadius: 18,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Center(
                child: Icon(
                  Icons.hourglass_top_rounded,
                  size: 44,
                  color: Color(0xFFEA580C),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Primary Title
          const Text(
            'നിങ്ങളുടെ പ്രൊഫൈൽ അഡ്മിന്റെ പരിശോധനയിലാണ്',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20.0,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
              height: 1.35,
              letterSpacing: 0.1,
            ),
          ),
          const SizedBox(height: 12),

          // Subtitle Message
          const Text(
            'നിങ്ങളുടെ പ്രൊഫൈൽ അഡ്മിന്റെ പരിശോധനയിലാണ്. അപ്രൂവൽ ലഭിച്ചതിന് ശേഷം മാത്രമേ ആപ്പ് ഉപയോഗിക്കാൻ കഴിയൂ.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              color: Color(0xFF475569),
              height: 1.55,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 18),

          // Realtime Live Status Pill with spinner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD97706)),
                  ),
                ),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Live Sync: Awaiting Admin Approval',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF92400E),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Center AdMob Native Ad Card
  Widget _buildNativeAdSection() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 14, top: 10, bottom: 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'SPONSORED',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF64748B),
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
          const NativeAdCard(isStatusLayout: true),
        ],
      ),
    );
  }

  /// Manual Refresh Button with live status indicator
  Widget _buildRefreshButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: _isCheckingStatus ? null : _manualRefreshStatus,
        icon: _isCheckingStatus
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.2,
                ),
              )
            : const Icon(Icons.sync_rounded, color: Colors.white, size: 22),
        label: Text(
          _isCheckingStatus
              ? 'Checking Live Status...'
              : 'Refresh Status (നില പരിശോധിക്കുക)',
          style: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: 0.2,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1B2A1E), // Kurichiyar Forest Green
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  /// Helpdesk & Direct WhatsApp Admin support
  Widget _buildHelpdeskCard() {
    return ListenableBuilder(
      listenable: SupportContactService.instance,
      builder: (context, _) {
        final contact = SupportContactService.instance.current;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.support_agent_rounded,
                color: Color(0xFF475569),
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Need Help or Quick Approval?',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Contact Admin Rineesh: ${contact.phone}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF64748B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${contact.email} • ${contact.websiteDisplay}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(
                  Icons.chat_bubble_rounded,
                  color: Color(0xFF2E7D32),
                ),
                tooltip: 'WhatsApp Admin',
                onPressed: _contactAdminWhatsApp,
              ),
            ],
          ),
        );
      },
    );
  }

  /// Family Tree Details registration prompt while waiting for approval
  Widget _buildFamilyRegistrationPrompt() {
    if (!FeatureToggleService.instance.isFamilyTreeEnabled) {
      return const SizedBox.shrink();
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBBF7D0), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.family_restroom, color: Colors.green.shade800, size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'അപ്രൂവൽ കാത്തിരിക്കുമ്പോൾ നിങ്ങളുടെ കുടുംബ വിവരങ്ങൾ ചേർക്കാം:',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF166534),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () {
              Navigator.pushNamed(context, '/family_registration');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'കുടുംബ വിവരങ്ങൾ ചേർക്കാം',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
