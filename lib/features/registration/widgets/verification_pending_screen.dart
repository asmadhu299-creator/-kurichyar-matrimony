import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:kurichiyar_matrimony/core/backend/canonical_identity.dart';
import 'package:kurichiyar_matrimony/core/services/main_screen_access_guard.dart';
import 'package:kurichiyar_matrimony/core/widgets/ad_banner_widget.dart';
import 'package:kurichiyar_matrimony/core/widgets/native_ad_card.dart';
import 'package:kurichiyar_matrimony/core/services/notification_manager.dart';
import 'package:kurichiyar_matrimony/core/services/registration_route_helper.dart';
import 'package:kurichiyar_matrimony/core/services/session_identity_guard.dart';
import 'package:kurichiyar_matrimony/core/services/feature_toggle_service.dart';
import 'package:kurichiyar_matrimony/core/services/approval_audio_notification_service.dart';
import 'package:kurichiyar_matrimony/core/services/firebase_auth_service.dart';
import 'package:kurichiyar_matrimony/core/services/support_contact_service.dart';
import 'package:kurichiyar_matrimony/features/registration/services/pending_status_watcher.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/post_registration_platform_prompt_card.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/waiting_consent_notice_card.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/waiting_youtube_video_card.dart';

typedef PendingApprovalScreen = VerificationPendingScreen;

class VerificationPendingScreen extends StatefulWidget {
  final FirebaseFirestore? firestoreOverride;
  final User? userOverride;

  const VerificationPendingScreen({
    super.key,
    this.firestoreOverride,
    this.userOverride,
  });

  @override
  State<VerificationPendingScreen> createState() =>
      _VerificationPendingScreenState();
}

class _VerificationPendingScreenState extends State<VerificationPendingScreen>
    with WidgetsBindingObserver {
  bool _isLoading = true;
  bool _isCheckingStatus = false;
  bool _isVerifyingGate = false;
  bool _recheckQueued = false;
  bool _hasRedirected = false;
  bool _wasBackgrounded = false;
  bool _consentTicked = false;
  String? _currentUserId;
  String? _memoizedStreamUid;
  String? _lastScheduledStreamDigest;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _memoizedDocStream;
  final Map<String, dynamic> _latestDocData = {};

  Timer? _loadingGuardTimer;
  Timer? _retryGateTimer;
  final PendingStatusWatcher _statusWatcher = PendingStatusWatcher();

  FirebaseFirestore? get _db =>
      widget.firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  User? get _fbUser =>
      widget.userOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final fbUser = _fbUser;
    if (fbUser != null) {
      final resolved = CanonicalIdentity.resolveEmailUid(
        email: fbUser.email,
        fallbackUid: fbUser.uid,
      );
      if (resolved.isNotEmpty) {
        _currentUserId = resolved;
      }
    }

    _initializeRealtimeListener();

    _loadingGuardTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasBackgrounded = true;
      _statusWatcher.pause();
      return;
    }
    if (state == AppLifecycleState.resumed &&
        _wasBackgrounded &&
        mounted &&
        !_hasRedirected) {
      _wasBackgrounded = false;
      unawaited(_silentResumeCheck());
    }
  }

  Future<void> _silentResumeCheck() async {
    try {
      final uid = (_currentUserId ?? await _resolveUserId() ?? '').trim();
      if (uid.isNotEmpty && _statusWatcher.isActive) {
        await _statusWatcher.refreshOnResume();
      }
      if (!mounted || _hasRedirected) return;
      final merged = <String, dynamic>{..._latestDocData};
      if (merged.isNotEmpty) {
        await _evaluateGateAndNavigate(merged);
      }
    } catch (e) {
      debugPrint('[VerificationPendingScreen] Resume check notice: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _loadingGuardTimer?.cancel();
    _retryGateTimer?.cancel();
    _statusWatcher.dispose();
    super.dispose();
  }

  Future<String?> _resolveUserId() async {
    final prefs = await SharedPreferences.getInstance();
    final fbUser = _fbUser;
    final canonical = CanonicalIdentity.resolveEmailUid(
      email: fbUser?.email,
      fallbackUid: _latestDocData['email_uid']?.toString() ??
          _latestDocData['email']?.toString() ??
          prefs.getString('pending_user_email') ??
          prefs.getString('auth_user_email') ??
          prefs.getString('user_email') ??
          prefs.getString('pending_user_id') ??
          prefs.getString('auth_user_id') ??
          prefs.getString('user_id') ??
          prefs.getString('uid') ??
          fbUser?.uid,
      rawData: _latestDocData,
    );
    if (canonical.isNotEmpty) return canonical;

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
        if (cred?.user != null) {
          return CanonicalIdentity.resolveEmailUid(
            email: cred!.user!.email ?? email,
            fallbackUid: cred.user!.uid,
          );
        }
      } catch (e) {
        debugPrint('Auto sign-in fallback notice: $e');
      }
    }

    return null;
  }

  bool _isConsentTicked(Map<String, dynamic> data) {
    return _consentTicked ||
        CanonicalIdentity.hasWaitingConsentAccepted(_latestDocData) ||
        CanonicalIdentity.hasWaitingConsentAccepted(data);
  }

  bool _passesFirstApprovalCheck(Map<String, dynamic> data) {
    final fbUser = _fbUser;
    final targetEmailUid = CanonicalIdentity.resolveEmailUid(
      email: fbUser?.email,
      fallbackUid: _currentUserId ?? fbUser?.uid,
      rawData: data,
    );
    return CanonicalIdentity.isMainScreenEligibleMap(
      data,
      uid: targetEmailUid.isNotEmpty ? targetEmailUid : _currentUserId,
      email: fbUser?.email ??
          (CanonicalIdentity.isRealEmail(targetEmailUid)
              ? targetEmailUid
              : null),
      requireWaitingConsent: false,
    );
  }

  /// Performs a DOUBLE approval check across two separate reads/passes
  /// AND requires the consent card to be ticked.
  Future<
      ({
        bool allowed,
        bool hadTransientError,
        Map<String, dynamic>? verifiedData
      })> _verifyGate(Map<String, dynamic> data) async {
    if (!_isConsentTicked(data)) {
      return (allowed: false, hadTransientError: false, verifiedData: null);
    }
    if (!_passesFirstApprovalCheck(data)) {
      return (allowed: false, hadTransientError: false, verifiedData: null);
    }
    final db = _db;
    if (db == null) {
      return (allowed: false, hadTransientError: true, verifiedData: null);
    }

    final fbUser = _fbUser;
    final emailUid = CanonicalIdentity.resolveEmailUid(
      email: fbUser?.email,
      fallbackUid: _currentUserId ?? fbUser?.uid,
      rawData: data,
    );
    if (emailUid.isEmpty) {
      return (allowed: false, hadTransientError: false, verifiedData: null);
    }

    final res = await CanonicalIdentity.verifyDoubleApproval(
      db: db,
      emailUid: emailUid,
      primaryData: data,
      requireWaitingConsent: true,
    );
    return (
      allowed: res.approved && _isConsentTicked(data),
      hadTransientError: res.hadTransientError,
      verifiedData: res.serverData ?? data,
    );
  }

  bool _isDocumentDeleted(Map<String, dynamic> data) =>
      CanonicalIdentity.isDeletedMap(data);

  void _absorbIncomingData(Map<String, dynamic> data) {
    if (data.isEmpty) return;
    final existingCol = (_latestDocData['_col'] ?? '').toString().trim();
    final incomingCol = (data['_col'] ?? '').toString().trim();
    final suppressNonAuthoritativeGate = existingCol == 'kurichiyar_profiles' &&
        incomingCol.isNotEmpty &&
        incomingCol != 'kurichiyar_profiles' &&
        !CanonicalIdentity.isDeletedMap(data) &&
        data['is_rejected'] != true;

    if (!suppressNonAuthoritativeGate &&
        (incomingCol.isEmpty || incomingCol == 'kurichiyar_profiles') &&
        CanonicalIdentity.isApprovedMap(data)) {
      _latestDocData.remove('isApproved');
      _latestDocData.remove('admin_approved');
      _latestDocData.remove('approved');
    }

    const authoritativeKeys = {
      'is_approved',
      'isApproved',
      'admin_approved',
      'approved',
      'approval_status',
      'approvalStatus',
      'account_status',
      'accountStatus',
      'status',
      'registration_status',
      'reject_reason',
      'rejection_reason',
      'is_rejected',
      'is_deleted',
      'isDeleted',
      'waiting_consent_accepted',
      'waitingConsentAccepted',
      'waiting_consent_accepted_at',
      'screenMode',
      'screen_mode',
      'current_screen',
      'app_screen_override',
      'mode',
      'user_mode',
    };

    data.forEach((key, value) {
      if (suppressNonAuthoritativeGate &&
          (key == '_col' || key == '_id' || authoritativeKeys.contains(key))) {
        return;
      }
      if (value == null) return;
      final s = value.toString().trim();
      if (s.isEmpty || s == 'null' || s == 'undefined') return;
      _latestDocData[key] = value;
    });
    if (CanonicalIdentity.hasWaitingConsentAccepted(_latestDocData)) {
      _consentTicked = true;
    }
  }

  void _scheduleRetryGateCheck() {
    if (_hasRedirected || !mounted) return;
    _retryGateTimer?.cancel();
    _retryGateTimer = Timer(const Duration(seconds: 2), () {
      _retryGateTimer = null;
      if (mounted && !_hasRedirected) {
        unawaited(_evaluateGateAndNavigate(_latestDocData));
      }
    });
  }

  Future<void> _evaluateGateAndNavigate(Map<String, dynamic> data) async {
    if (_hasRedirected || !mounted) return;
    _absorbIncomingData(data);

    if (_isDocumentDeleted(_latestDocData)) {
      _navigateToGuest();
      return;
    }

    if (_isVerifyingGate) {
      _recheckQueued = true;
      return;
    }

    // Strict requirement: Consent card must be ticked AND double approval must pass
    if (!_isConsentTicked(_latestDocData) ||
        !_passesFirstApprovalCheck(_latestDocData)) {
      return;
    }

    _isVerifyingGate = true;
    bool retryTransient = false;
    try {
      final gateResult = await _verifyGate(_latestDocData);
      if (gateResult.allowed && mounted && !_hasRedirected) {
        await _navigateToHome(verifiedData: gateResult.verifiedData);
      } else if (gateResult.hadTransientError && mounted && !_hasRedirected) {
        retryTransient = true;
      }
    } finally {
      _isVerifyingGate = false;
      if (mounted && !_hasRedirected) {
        if (_recheckQueued) {
          _recheckQueued = false;
          scheduleMicrotask(() {
            if (mounted && !_hasRedirected) {
              unawaited(_evaluateGateAndNavigate(_latestDocData));
            }
          });
        } else if (retryTransient) {
          _scheduleRetryGateCheck();
        }
      } else {
        _recheckQueued = false;
      }
    }
  }

  void _navigateToGuest() async {
    if (_hasRedirected) return;
    _hasRedirected = true;
    _retryGateTimer?.cancel();
    _retryGateTimer = null;

    _statusWatcher.dispose();
    await RegistrationRouteHelper.clearStaleSession();

    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/guest', (route) => false);
  }

  Future<void> _navigateToHome({Map<String, dynamic>? verifiedData}) async {
    if (_hasRedirected || !mounted) return;
    final payload = verifiedData ?? _latestDocData;
    if (!_isConsentTicked(payload) || !_passesFirstApprovalCheck(payload)) {
      return;
    }

    _hasRedirected = true;
    if (verifiedData != null) {
      _latestDocData.addAll(verifiedData);
    }
    _retryGateTimer?.cancel();
    _retryGateTimer = null;
    _statusWatcher.dispose();

    final fbUser = _fbUser;
    final prefs = await SharedPreferences.getInstance();
    final email = CanonicalIdentity.normalizeEmail(
      fbUser?.email ??
          _latestDocData['email']?.toString() ??
          prefs.getString('pending_user_email') ??
          prefs.getString('auth_user_email'),
    );
    final uid = CanonicalIdentity.resolveEmailUid(
      email: email,
      fallbackUid: _currentUserId ?? fbUser?.uid,
      rawData: _latestDocData,
    );

    if (uid.isNotEmpty) {
      try {
        await SessionIdentityGuard.recordApprovedOwner(
          prefs,
          uid: uid,
          email: email,
          consentAccepted: true,
        );
        await prefs.setBool('is_verified', true);
        MainScreenAccessGuard.markSessionVerified(
          uid,
          authUid: fbUser?.uid,
        );
        await RegistrationRouteHelper.persistWebSession(
          uid: uid,
          email: email,
          authUid: fbUser?.uid,
          status: 'approved',
          isSubmitted: false,
          consentAccepted: true,
        );
      } catch (e) {
        debugPrint('Persist web session error: $e');
      }
    }

    if (widget.firestoreOverride == null && Firebase.apps.isNotEmpty) {
      try {
        unawaited(
          ApprovalAudioNotificationService.instance
              .playApprovalSuccessTuneOnce(
                uid: uid.isNotEmpty ? uid : (fbUser?.uid ?? ''),
                email: email,
              )
              .catchError((_) {}),
        );
      } catch (e) {
        debugPrint('Approval audio trigger error: $e');
      }
    }

    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
  }

  Future<void> _initializeRealtimeListener() async {
    if (_db == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final uid = await _resolveUserId();
      if (!mounted) return;
      if (uid != null && uid.isNotEmpty && _currentUserId != uid) {
        setState(() => _currentUserId = uid);
      }

      try {
        if (Firebase.apps.isNotEmpty && uid != null && uid.isNotEmpty) {
          await NotificationManager.instance.registerFCMToken(uid);
        }
      } catch (_) {}

      await _statusWatcher.start(
        uid: uid,
        onData: (data) {
          unawaited(_evaluateGateAndNavigate(data));
        },
        onApproved: () {
          unawaited(_evaluateGateAndNavigate(_latestDocData));
        },
        onDeleted: _navigateToGuest,
        firestoreOverride: widget.firestoreOverride,
        userOverride: widget.userOverride,
      );
    } catch (e) {
      debugPrint('[VerificationPendingScreen] Listener init error: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _manualRefreshStatus() async {
    if (_isCheckingStatus) return;
    setState(() => _isCheckingStatus = true);

    try {
      final user = _fbUser;
      final uid = (_currentUserId ?? await _resolveUserId() ?? '').trim();

      await _statusWatcher.checkServerNow(
        uid: uid.isNotEmpty ? uid : user?.uid,
        onData: (data) {
          _absorbIncomingData(data);
        },
        onApproved: () {},
        onDeleted: _navigateToGuest,
      );

      if (!mounted || _hasRedirected) return;

      final merged = <String, dynamic>{..._latestDocData};
      final gateResult = await _verifyGate(merged);
      if (!mounted || _hasRedirected) return;
      if (gateResult.allowed) {
        await _navigateToHome(verifiedData: gateResult.verifiedData);
        return;
      }

      final consentDone = _isConsentTicked(merged);
      final firstApproved = _passesFirstApprovalCheck(merged);
      final message = !firstApproved
          ? 'Profile is still under review by Admin. It will open automatically once approved.'
          : (!consentDone
              ? 'സമ്മത കാർഡ് ടിക്ക് ചെയ്യുകയും അഡ്മിൻ അപ്രൂവൽ ലഭിക്കുകയും ചെയ്താലേ മെയിൻ സ്ക്രീനിലേക്ക് കയറാൻ കഴിയൂ.'
              : 'അപ്രൂവൽ വീണ്ടും പരിശോധിക്കുന്നു. ദയവായി കാത്തിരിക്കുക.');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.hourglass_top_rounded,
                  color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFFE65100),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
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
    _statusWatcher.dispose();
    try {
      if (Firebase.apps.isNotEmpty) {
        await FirebaseAuth.instance.signOut();
      }
    } catch (_) {}
    await RegistrationRouteHelper.clearStaleSession();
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
              Navigator.pushNamedAndRemoveUntil(
                  context, '/guest', (route) => false);
            },
          ),
          title: const Text(
            'Account Under Verification',
            overflow: TextOverflow.ellipsis,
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
              final fbUser = _fbUser;
              final db = _db;
              final effectiveUid = CanonicalIdentity.resolveEmailUid(
                email: fbUser?.email,
                fallbackUid: _currentUserId ?? fbUser?.uid,
                rawData: _latestDocData,
              );
              final cleanStreamUid = effectiveUid.trim();
              if (db != null &&
                  cleanStreamUid.isNotEmpty &&
                  (_memoizedStreamUid != cleanStreamUid ||
                      _memoizedDocStream == null)) {
                _memoizedStreamUid = cleanStreamUid;
                _memoizedDocStream = db
                    .collection('kurichiyar_profiles')
                    .doc(cleanStreamUid)
                    .snapshots()
                    .handleError((_) {});
              }
              return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: cleanStreamUid.isNotEmpty ? _memoizedDocStream : null,
                builder: (context, snapshot) {
                  final bool isStreamWaiting =
                      snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData;

                  final rawSnapData = (snapshot.hasData &&
                          snapshot.data != null &&
                          snapshot.data!.exists)
                      ? snapshot.data!.data()
                      : null;
                  final docData = rawSnapData == null
                      ? const <String, dynamic>{}
                      : <String, dynamic>{
                          '_col': 'kurichiyar_profiles',
                          '_id': snapshot.data!.id,
                          ...rawSnapData,
                          if ((rawSnapData['id'] ?? '')
                              .toString()
                              .trim()
                              .isEmpty)
                            'id': snapshot.data!.id,
                        };

                  if (!_hasRedirected && docData.isNotEmpty) {
                    final snapConsent = _isConsentTicked(docData);
                    final curConsent = _isConsentTicked(_latestDocData);
                    final snapApproved =
                        CanonicalIdentity.isApprovedMap(docData);
                    final curApproved =
                        CanonicalIdentity.isApprovedMap(_latestDocData);
                    final snapStatus =
                        (docData['approval_status'] ?? docData['status'] ?? '')
                            .toString()
                            .toLowerCase()
                            .trim();
                    final curStatus = (_latestDocData['approval_status'] ??
                            _latestDocData['status'] ??
                            '')
                        .toString()
                        .toLowerCase()
                        .trim();
                    final streamDigest =
                        '$snapConsent|$snapApproved|${docData['is_approved']}|${docData['isApproved']}|$snapStatus';
                    final hasMeaningfulDiff = (snapConsent != curConsent) ||
                        (snapApproved != curApproved) ||
                        (docData['is_approved'] !=
                            _latestDocData['is_approved']) ||
                        (snapStatus.isNotEmpty && snapStatus != curStatus);
                    if (streamDigest != _lastScheduledStreamDigest ||
                        hasMeaningfulDiff) {
                      _lastScheduledStreamDigest = streamDigest;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && !_hasRedirected) {
                          unawaited(_evaluateGateAndNavigate(docData));
                        }
                      });
                    }
                  }

                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if ((isStreamWaiting &&
                                _isLoading &&
                                _latestDocData.isEmpty &&
                                (_currentUserId == null ||
                                    _currentUserId!.isEmpty)) ||
                            _isCheckingStatus)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 8.0),
                            child: LinearProgressIndicator(
                              backgroundColor: Color(0xFFFFECB3),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFFE65100)),
                              minHeight: 3,
                            ),
                          ),
                        const SizedBox(height: 10),
                        _buildWaitingAnimationCard(),
                        const SizedBox(height: 16),
                        WaitingConsentNoticeCard(
                          explicitEmailUid: CanonicalIdentity.resolveEmailUid(
                            email:
                                fbUser?.email ?? docData['email']?.toString(),
                            fallbackUid: effectiveUid,
                            rawData: docData,
                          ),
                          remoteAccepted: _isConsentTicked(docData),
                          remoteAcceptedAt:
                              docData['waiting_consent_accepted_at']
                                  ?.toString(),
                          onAccepted: () {
                            if (!mounted) return;
                            if (!_consentTicked) {
                              setState(() => _consentTicked = true);
                            }
                            _latestDocData['waiting_consent_accepted'] = true;
                            unawaited(_evaluateGateAndNavigate(_latestDocData));
                          },
                        ),
                        const SizedBox(height: 16),
                        const PostRegistrationPlatformPromptCard(),
                        const WaitingYoutubeVideoCard(),
                        const SizedBox(height: 20),
                        _buildNativeAdSection(),
                        const SizedBox(height: 20),
                        _buildRefreshButton(),
                        const SizedBox(height: 16),
                        _buildFamilyRegistrationPrompt(),
                        const SizedBox(height: 16),
                        _buildHelpdeskCard(),
                        const SizedBox(height: 14),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.pushNamedAndRemoveUntil(
                                context, '/guest', (route) => false);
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
          Container(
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
          const SizedBox(height: 20),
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
                Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: Color(0xFFD97706),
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
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: 0.2,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1B2A1E),
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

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
                child: Icon(Icons.family_restroom,
                    color: Colors.green.shade800, size: 22),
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
