import 'dart:async';
import 'package:flutter/material.dart';
import '../localization/app_lang.dart';
import '../localization/localization_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/models.dart';
import '../services/status_service.dart';
import '../services/match_status_security_service.dart';
import 'chat_filter.dart';
import '../kurichiyar_logic_engine.dart';
import '../../features/subscriptions/subscription_service.dart';
import '../security/flutter_window_manager.dart';
import '../services/local_cache_service.dart';
import '../../features/clan_feed/tharavadu_list.dart';
import 'photo_helper.dart';
import 'email_helper.dart';
import '../services/locked_profile_persistence_service.dart';
import '../services/main_screen_access_guard.dart';
import '../services/profile_email_lookup_helper.dart';
import '../services/session_identity_guard.dart';
import '../backend/canonical_identity.dart';
import '../services/verified_entitlement_registry.dart';
import '../../features/dashboard/services/drawer_profile_cache.dart';

class MockData extends ChangeNotifier {
  static final MockData _instance = MockData._internal();
  factory MockData() => _instance;
  MockData._internal() {
    _loadInitialProfilesFromCache();
    if (Firebase.apps.isNotEmpty) {
      listenToTharavadStories();
    }
  }

  /// Helper to get an existing photo or return safe fallback.
  String getOrCreatePhotoUrl(
    dynamic input, {
    String? id,
    Gender? gender,
    String fallback = '',
  }) {
    final safeUrl = getSafePhotoUrl(input, fallback: fallback);
    if (safeUrl.isNotEmpty) return safeUrl;
    return fallback;
  }

  static String resolvePhotoUrl(
    dynamic input, {
    String? id,
    Gender? gender,
    String fallback = '',
  }) {
    final safeUrl = getSafePhotoUrl(input, fallback: fallback);
    if (safeUrl.isNotEmpty) return safeUrl;
    return fallback;
  }

  StreamSubscription? _globalProfilesSub;

  void notifyDataChanged() {
    notifyListeners();
  }

  void _loadInitialProfilesFromCache() {
    try {
      final cached = LocalCacheService.instance.getCachedProfilesList();
      final deletedIds = LocalCacheService.instance.getDeletedProfileIds();
      final List<UserProfile> loaded = [];
      for (final m in cached) {
        final id = m['id']?.toString() ?? '';
        if (id.isNotEmpty && !deletedIds.contains(id)) {
          try {
            loaded.add(UserProfile.fromMap(m));
          } catch (_) {}
        }
      }
      if (loaded.isNotEmpty) {
        _profiles = loaded;
        _isProfilesSynced = true;
        notifyListeners();
        debugPrint('[MockData] Preloaded ${loaded.length} profiles from Local Hive Cache (0 Firebase reads)');
      }
    } catch (e) {
      debugPrint('[MockData] Local cache preload note: $e');
    }
  }

  void deleteProfilePhoto(String userId, String cleanEmail) {
    if (_currentUser?.id == userId || (_currentUser?.email.isNotEmpty == true && _currentUser?.email == cleanEmail)) {
      _currentUser = _currentUser?.copyWith(photoUrl: '');
    }
    final idx = _profiles.indexWhere((p) => p.id == userId || (cleanEmail.isNotEmpty && p.email == cleanEmail));
    if (idx != -1) {
      _profiles[idx] = _profiles[idx].copyWith(photoUrl: '');
    }
    notifyListeners();
  }

  void syncProfileData(
    UserProfile updatedProfile, {
    bool allowAssignCurrentUser = false,
  }) {
    if (LocalCacheService.instance.isProfileDeleted(updatedProfile.id) ||
        updatedProfile.accountStatus.name.toLowerCase() == 'deleted') {
      removeProfile(updatedProfile.id);
      return;
    }

    // Preserve valid name, email, and photoUrl from existing _currentUser if updatedProfile has defaults
    if (_currentUser != null &&
        (_currentUser!.id == updatedProfile.id ||
            (_currentUser!.email.isNotEmpty && _currentUser!.email == updatedProfile.email))) {
      final safeOldName = _currentUser!.name;
      final safeOldPhoto = getSafePhotoUrl(_currentUser);
      final safeOldEmail = getSafeEmail(_currentUser!.email);

      final newName = updatedProfile.name;
      final newPhoto = getSafePhotoUrl(updatedProfile);
      final newEmail = getSafeEmail(updatedProfile.email);

      final resolvedName = (newName.isNotEmpty && newName != 'അംഗം' && newName != 'Unknown')
          ? newName
          : safeOldName;
      final resolvedPhoto = newPhoto.isNotEmpty ? newPhoto : safeOldPhoto;
      final resolvedEmail = newEmail.isNotEmpty ? newEmail : safeOldEmail;

      updatedProfile = updatedProfile.copyWith(
        name: resolvedName,
        photoUrl: resolvedPhoto,
        email: resolvedEmail,
      );
    }

    final idx = _profiles.indexWhere((p) => p.id == updatedProfile.id || (p.email.isNotEmpty && p.email == updatedProfile.email));
    if (idx != -1) {
      _profiles[idx] = updatedProfile;
    } else {
      _profiles.add(updatedProfile);
    }
    User? authUser;
    try {
      if (Firebase.apps.isNotEmpty) {
        authUser = FirebaseAuth.instance.currentUser;
      }
    } catch (_) {}

    final matchesExistingCurrent = _currentUser != null &&
        (_currentUser!.id == updatedProfile.id ||
            (_currentUser!.email.isNotEmpty && _currentUser!.email == updatedProfile.email));
    final matchesFirebaseAuth = authUser != null &&
        SessionIdentityGuard.profileMatchesFirebaseUser(updatedProfile, authUser);

    final canAssignCurrent = matchesExistingCurrent ||
        matchesFirebaseAuth ||
        (allowAssignCurrentUser &&
            _currentUser == null &&
            (authUser == null ||
                SessionIdentityGuard.profileMatchesFirebaseUser(updatedProfile, authUser)));

    if (canAssignCurrent) {
      _currentUser = updatedProfile;
      unawaited(LockedProfilePersistenceService.saveLockedProfile(updatedProfile));
      unawaited(DrawerProfileCache.instance.updateFromProfile(updatedProfile));
    }
    notifyListeners();
  }

  UserProfile? _currentUser;
  UserProfile? get currentUser => _currentUser;

  void clearCurrentUserMemory() {
    _currentUserFirestoreSub?.cancel();
    _currentUser = null;
    notifyListeners();
  }

  void setCurrentUser(UserProfile user) {
    _currentUser = user;
    final idx = _profiles.indexWhere((p) => p.id == user.id);
    if (idx != -1) {
      _profiles[idx] = user;
    } else {
      _profiles.add(user);
    }
    notifyListeners();
  }

  /// Refreshes subscription state only from a server-verified entitlement record.
  Future<void> syncUserSubscriptionFromFirestore([String? userId]) async {
    final authUser = FirebaseAuth.instance.currentUser;
    final email = CanonicalIdentity.normalizeEmail(authUser?.email);
    if (!CanonicalIdentity.isRealEmail(email)) return;
    final uid = CanonicalIdentity.resolveEmailUid(email: email);
    VerifiedEntitlementRegistry.clear(uid);
    final current = _currentUser;
    if (current == null ||
        !SessionIdentityGuard.profileMatchesIdentity(
          current,
          uid: uid,
          email: email,
        )) {
      return;
    }

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('subscription_entitlements')
          .doc(uid)
          .get(const GetOptions(source: Source.server));
      final data = snapshot.data();
      final expiryValue = data?['expires_at'];
      final expiry = expiryValue is Timestamp
          ? expiryValue.toDate()
          : DateTime.tryParse(expiryValue?.toString() ?? '');
      final isLifetime = data?['is_lifetime_paid'] == true;
      final rawTier = data == null
          ? null
          : (data['tier_id'] ?? data['subscription_tier'] ?? data['plan_tier'])
              ?.toString()
              .toLowerCase()
              .trim();
      final hasKnownTier = const {
        'tier1', 'gold', 'tier2', 'diamond', 'tier3', 'platinum', 'stealth', 'lifetime',
      }.contains(rawTier);
      final verified = snapshot.exists &&
          data != null &&
          CanonicalIdentity.normalizeEmail(data['email_uid']?.toString()) == uid &&
          data['status']?.toString().toLowerCase().trim() == 'active' &&
          data['payment_verified'] == true &&
          data['verified_by'] == 'SERVER_PAYMENT_VERIFIER' &&
          hasKnownTier &&
          (isLifetime || (expiry != null && expiry.isAfter(DateTime.now())));
      if (verified) {
        VerifiedEntitlementRegistry.setVerifiedActive(
          uid,
          isLifetime ? DateTime.utc(9999, 12, 31) : expiry!,
        );
      } else {
        VerifiedEntitlementRegistry.clear(uid);
      }
      final effectiveTier = verified ? rawTier : null;
      final tier = switch (effectiveTier) {
        'tier1' || 'gold' => SubscriptionTier.tier1,
        'tier2' || 'diamond' => SubscriptionTier.tier2,
        'tier3' || 'platinum' || 'lifetime' => SubscriptionTier.tier3,
        'stealth' => SubscriptionTier.stealth,
        _ => SubscriptionTier.free,
      };
      final activeTier = verified ? tier : SubscriptionTier.free;
      final planTier = effectiveTier;
      final updatedStatus = current.accountStatusDetails.copyWith(
        isPremium: verified,
        planStatus: verified ? 'active' : 'inactive',
        planTier: planTier,
      );
      _currentUser = current.copyWith(
        subscriptionTier: activeTier,
        subscriptionEndDate: verified ? expiry : null,
        accountStatusDetails: updatedStatus,
        planTier: planTier,
      );
      final idx = _profiles.indexWhere((profile) => profile.id == current.id);
      if (idx != -1) _profiles[idx] = _currentUser!;
      notifyListeners();
    } catch (e) {
      VerifiedEntitlementRegistry.clear(uid);
      debugPrint('[MockData] Error syncing subscription from Firestore: $e');
    }
  }

  String get currentUserMotherTharavad {
    String raw = (_currentUser?.motherTharavadu ?? _currentUser?.motherTharavadName ?? '').trim();
    final hName = _currentUser?.houseName?.trim();
    if (hName != null && hName.isNotEmpty && raw.toLowerCase().contains(hName.toLowerCase())) {
      raw = raw
          .replaceAll(RegExp(r'\b' + RegExp.escape(hName) + r'\b', caseSensitive: false), '')
          .replaceAll(RegExp(r'[\(\)]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }
    if (raw.isNotEmpty) return raw;
    if (_currentUser != null && _currentUser!.motherClanId > 0) {
      final clan = TharavaduService.getClanById(_currentUser!.motherClanId);
      if (clan != null) return clan.displayLabel;
    }
    return '';
  }
  String get currentUserFatherTharavad =>
      (_currentUser?.fatherTharavadu ?? '').trim();
  String get currentUserMoiety =>
      KurichiyarLogicEngine.getMoiety(currentUserMotherTharavad);

  SubscriptionTier? pendingCheckoutTier;
  String? pendingCheckoutPlanName;

  void setPendingCheckout(SubscriptionTier tier, [String? planName]) {
    pendingCheckoutTier = tier;
    pendingCheckoutPlanName = planName;
    notifyListeners();
  }

  void clearPendingCheckout() {
    pendingCheckoutTier = null;
    pendingCheckoutPlanName = null;
    notifyListeners();
  }

  List<UserProfile> _profiles = [];
  List<UserProfile> get profiles => _profiles;

  UserProfile? getProfileById(String id) {
    try {
      return _profiles.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  void removeProfile(dynamic id) {
    final targetStr = id.toString();
    _profiles.removeWhere((p) => p.id.toString() == targetStr);
    notifyListeners();
  }

  List<StatusPost> _statusPosts = [];
  List<StatusPost> get statusPosts => _statusPosts;

  List<TharavadStory> _tharavadStories = [];
  List<TharavadStory> get tharavadStories => _tharavadStories;

  List<CommunityHistory> _history = [];
  List<CommunityHistory> get history => _history;

  List<Announcement> _announcements = [];
  List<Announcement> get announcements => _announcements;

  String _dailyProverb =
      '"ഇല്ലപ്പൊരുത്തം കുലത്തിന്റെ മഹിമ; തറവാട്ടു പാരമ്പര്യം നന്മയുടെ വെളിച്ചം."';
  String get dailyProverb => _dailyProverb;

  void updateDailyProverb(String text) {
    _dailyProverb = text;
    notifyListeners();
  }

  void updateAnnouncements(List<Announcement> list) {
    _announcements = list;
    notifyListeners();
  }

  void updateHistory(List<CommunityHistory> list) {
    _history = list;
    notifyListeners();
  }

  void updateStatusPosts(List<StatusPost> list) {
    _statusPosts = list;
    notifyListeners();
  }

  void removeStatusPost(String postId) {
    _statusPosts.removeWhere((p) => p.id == postId);
    notifyListeners();
  }

  void updateTharavadStories(List<TharavadStory> list) {
    _tharavadStories = list;
    notifyListeners();
  }

  void removeTharavadStory(String storyId) {
    _tharavadStories.removeWhere((s) => s.id == storyId);
    notifyListeners();
  }

  StreamSubscription? _storiesSub;

  Future<void> fetchStoriesFromFirestore() async {
    try {
      final cutoff = DateTime.now().subtract(const Duration(hours: 24));
      final fsSnap = await FirebaseFirestore.instance
          .collection('stories')
          .where('created_at', isGreaterThanOrEqualTo: Timestamp.fromDate(cutoff))
          .orderBy('created_at', descending: true)
          .limit(30)
          .get(const GetOptions(source: Source.serverAndCache));

      final List<TharavadStory> stories = [];
      for (final doc in fsSnap.docs) {
        final data = Map<String, dynamic>.from(doc.data());
        stories.add(TharavadStory.fromMap({
          'id': doc.id,
          'creator_id': data['user_id']?.toString() ?? data['creator_id']?.toString(),
          'clan_id': data['clan_id'] ?? data['tharavad_id'] ?? 0,
          'content': data['content'] ?? data['caption'] ?? '',
          'media_url': data['media_url'] ?? data['photo_url'],
          'created_at': data['created_at'] is Timestamp
              ? (data['created_at'] as Timestamp).toDate().toIso8601String()
              : data['created_at']?.toString(),
          'expires_at': data['expires_at']?.toString(),
        }));
      }

      _tharavadStories = stories;
      notifyListeners();
      debugPrint('Fetched ${_tharavadStories.length} active stories from Firestore');
    } catch (e) {
      debugPrint('Error fetching tharavad stories from Firestore: $e');
    }
  }

  void listenToTharavadStories() {
    // Spark Plan Optimization: Fetch stories once on demand using serverAndCache instead of permanent stream
    fetchStoriesFromFirestore();
  }

  void muteUser(String targetUserId) {
    if (_currentUser == null) return;
    final muted = List<String>.from(_currentUser!.mutedUserIds);
    if (!muted.contains(targetUserId)) {
      muted.add(targetUserId);
      _currentUser = _currentUser!.copyWith(mutedUserIds: muted);
      notifyListeners();

      // Persist to Firestore
      FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(_currentUser!.id)
          .set({'muted_user_ids': muted}, SetOptions(merge: true))
          .catchError((e) => debugPrint('Failed to save mute: $e'));
      FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUser!.id)
          .set({'muted_user_ids': muted}, SetOptions(merge: true))
          .catchError((_) {});
    }
  }

  Map<String, List<StatusPost>> get groupedStatusPosts {
    if (_currentUser == null) return {};
    final Map<String, List<StatusPost>> grouped = {};
    for (var post in _statusPosts.where(
      (p) => !p.isExpired && !_currentUser!.mutedUserIds.contains(p.creatorId),
    )) {
      if (!grouped.containsKey(post.creatorId)) {
        grouped[post.creatorId] = [];
      }
      grouped[post.creatorId]!.add(post);
    }
    return grouped;
  }

  final List<MutualAgreement> _agreements = [];
  List<MutualAgreement> get agreements => List.unmodifiable(_agreements);

  void updateAgreement(MutualAgreement agreement) {
    final idx = _agreements.indexWhere((a) => a.id == agreement.id);
    if (idx != -1) {
      _agreements[idx] = agreement;
      notifyListeners();
    }
  }

  // Settings State
  Locale _appLocale = const Locale('ml');
  Locale get appLocale => _appLocale;

  Future<void> initLocale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedLang = prefs.getString('selected_locale');
      if (savedLang != null && ['ml', 'en', 'hi'].contains(savedLang)) {
        _appLocale = Locale(savedLang);
        LocalizationService.instance
            .setLanguage(appLangServiceName(appLangFromCode(savedLang)));
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading saved locale: $e');
    }
  }

  void setLocale(Locale locale) async {
    if (!['ml', 'en', 'hi'].contains(locale.languageCode)) return;
    _appLocale = locale;
    LocalizationService.instance
        .setLanguage(appLangServiceName(appLangFromCode(locale.languageCode)));
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('selected_locale', locale.languageCode);
    } catch (e) {
      debugPrint('Error saving locale: $e');
    }
  }

  bool _notificationsEnabled = true;
  bool get notificationsEnabled => _notificationsEnabled;
  void toggleNotifications(bool value) {
    _notificationsEnabled = value;
    notifyListeners();
  }

  bool _hideProfile = false;
  bool get hideProfile => _hideProfile;
  void togglePrivacy(bool value) {
    _hideProfile = value;
    notifyListeners();
  }

  Future<void> updateAllowDirectMessages(bool value) async {
    if (_currentUser == null) return;
    _currentUser = _currentUser!.copyWith(allowDirectMessages: value);
    final idx = _profiles.indexWhere((p) => p.id == _currentUser!.id);
    if (idx != -1) {
      _profiles[idx] = _profiles[idx].copyWith(allowDirectMessages: value);
    }
    notifyListeners();

    try {
      await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(_currentUser!.id)
          .set({'allow_direct_messages': value}, SetOptions(merge: true));
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUser!.id)
          .set({'allow_direct_messages': value}, SetOptions(merge: true));
      debugPrint('Persisted allow_direct_messages to Firestore');
    } catch (e) {
      debugPrint('Failed to persist allow_direct_messages: $e');
    }
  }

  Future<void> updateAllowScreenshot(bool value) async {
    if (_currentUser == null) return;
    _currentUser = _currentUser!.copyWith(allowScreenshot: value);
    final idx = _profiles.indexWhere((p) => p.id == _currentUser!.id);
    if (idx != -1) {
      _profiles[idx] = _profiles[idx].copyWith(allowScreenshot: value);
    }
    notifyListeners();

    // Dynamically update window flags immediately
    try {
      if (value) {
        await FlutterWindowManager.clearFlags(FlutterWindowManager.FLAG_SECURE);
      } else {
        await FlutterWindowManager.addFlags(FlutterWindowManager.FLAG_SECURE);
      }
    } catch (e) {
      debugPrint('[Security] Failed to dynamically update FlutterWindowManager flags: $e');
    }

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUser!.id)
          .set({
            'allowScreenshot': value,
            'allow_screenshot': value,
            'screenshot_blocked': !value,
          }, SetOptions(merge: true));
      await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(_currentUser!.id)
          .set({
            'allowScreenshot': value,
            'allow_screenshot': value,
            'screenshot_blocked': !value,
          }, SetOptions(merge: true));
      debugPrint('[Security] Persisted allowScreenshot to Firestore: $value');
    } catch (e) {
      debugPrint('[Security] Failed to persist allowScreenshot to Firestore: $e');
    }
  }

  bool _adsEnabled = false;
  bool get adsEnabled => _adsEnabled;

  Future<void> syncAdStatus() async {
    try {
      DocumentSnapshot<Map<String, dynamic>>? doc;
      try {
        doc = await FirebaseFirestore.instance
            .collection('app_config')
            .doc('ads_enabled')
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        try {
          doc = await FirebaseFirestore.instance
              .collection('app_config')
              .doc('ads_enabled')
              .get(const GetOptions(source: Source.cache));
        } catch (_) {}
      }

      if (doc != null && doc.exists && doc.data() != null) {
        final val = doc.data()!['config_value'] ??
            doc.data()!['enabled'] ??
            doc.data()!['value'];
        _adsEnabled = val == true || val == 'true';
        debugPrint("Current Ad Status: $_adsEnabled");
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Ad status sync notice: $e');
    }
  }

  final List<AppNotification> _notifications = [];
  List<AppNotification> get notifications => List.unmodifiable(_notifications);

  void addNotification(AppNotification notification) {
    _notifications.insert(0, notification);
    notifyListeners();
  }

  void markNotificationAsRead(String id) {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx != -1) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true);
      notifyListeners();
    }
  }

  int get unreadNotificationsCount {
    if (_currentUser == null) return 0;
    return _notifications
        .where(
          (n) =>
              !n.isRead && (n.userId.isEmpty || n.userId == _currentUser!.id),
        )
        .length;
  }

  // Local report log — used as admin dashboard fallback when Cloud DB unavailable
  final List<Map<String, dynamic>> _postReports = [];
  List<Map<String, dynamic>> get postReports => List.unmodifiable(_postReports);

  /// Appends a report record to the local mock admin log.
  void logReport(Map<String, dynamic> report) {
    _postReports.add(report);
    notifyListeners();
  }

  // Simple inbox messages storage: candidateId -> list of messages
  final Map<String, List<Map<String, dynamic>>> _chats = {};
  Map<String, List<Map<String, dynamic>>> get chats => _chats;

  // Clan Photo Submissions Admin Mock State
  final List<ClanPhotoSubmission> _clanPhotoSubmissions = [];
  List<ClanPhotoSubmission> get clanPhotoSubmissions =>
      List.unmodifiable(_clanPhotoSubmissions);

  void submitClanPhoto(
    int clanId,
    String photoUrl, {
    bool isProfilePhoto = true,
  }) {
    if (_currentUser == null) return;
    _clanPhotoSubmissions.add(
      ClanPhotoSubmission(
        id: 'photo_${DateTime.now().millisecondsSinceEpoch}',
        clanId: clanId,
        submitterId: _currentUser!.id,
        photoUrl: photoUrl,
        status: ClanPhotoStatus.approved, // Auto-approve for user uploads
        isProfilePhoto: isProfilePhoto,
        submittedAt: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  Future<void> syncClanPhotos() async {
    // 1. Local cleanup of all submissions older than 7 days (7-Day Auto-Expiry)
    final limit = DateTime.now().subtract(const Duration(days: 7));
    _clanPhotoSubmissions.removeWhere((p) => p.submittedAt.isBefore(limit));

    // 2. Fetch from Firestore tharavadu_photo_requests
    try {
      final snap = await FirebaseFirestore.instance
          .collection('tharavadu_photo_requests')
          .where('status', isEqualTo: 'pending')
          .get();

      final List<ClanPhotoSubmission> fetched = snap.docs.map((doc) {
        final row = doc.data();
        return ClanPhotoSubmission(
          id: doc.id,
          clanId: row['clan_id'] is int
              ? row['clan_id']
              : int.tryParse(row['clan_id']?.toString() ?? '0') ?? 0,
          submitterId: row['submitter_id'] as String? ?? '',
          photoUrl: row['photo_url'] as String? ?? '',
          status: ClanPhotoStatus.pending,
          isProfilePhoto: row['is_profile_photo'] as bool? ?? true,
          likesCount: row['likes_count'] as int? ?? 0,
          submittedAt: row['created_at'] is Timestamp
              ? (row['created_at'] as Timestamp).toDate()
              : (DateTime.tryParse(row['created_at'].toString()) ??
                  DateTime.now()),
        );
      }).toList();

      _clanPhotoSubmissions.removeWhere(
        (p) => p.status == ClanPhotoStatus.pending,
      );
      _clanPhotoSubmissions.addAll(fetched);
      notifyListeners();
    } catch (e) {
      debugPrint('Sync clan photos from DB failed: $e');
    }
  }

  void approveClanPhoto(String submissionId) {
    final idx = _clanPhotoSubmissions.indexWhere((p) => p.id == submissionId);
    if (idx != -1) {
      _clanPhotoSubmissions[idx] = _clanPhotoSubmissions[idx].copyWith(
        status: ClanPhotoStatus.approved,
      );
      notifyListeners();
    }
  }

  void rejectClanPhoto(String submissionId) {
    final idx = _clanPhotoSubmissions.indexWhere((p) => p.id == submissionId);
    if (idx != -1) {
      _clanPhotoSubmissions[idx] = _clanPhotoSubmissions[idx].copyWith(
        status: ClanPhotoStatus.rejected,
      );
      notifyListeners();
    }
  }

  String? getApprovedClanPhoto(int clanId) {
    final approvedList = _clanPhotoSubmissions
        .where(
          (p) => p.clanId == clanId && p.status == ClanPhotoStatus.approved,
        )
        .toList();

    if (approvedList.isEmpty) return null;

    // 1. Prioritize photos tagged specifically as Tharavadu Profile Photo
    final taggedList = approvedList.where((p) => p.isProfilePhoto).toList();
    if (taggedList.isNotEmpty) {
      // Sort by highest likes, then most recent date
      taggedList.sort((a, b) {
        final cmp = b.likesCount.compareTo(a.likesCount);
        if (cmp != 0) return cmp;
        return b.submittedAt.compareTo(a.submittedAt);
      });
      return taggedList.first.photoUrl;
    }

    // 2. Fallback to most recent approved photo
    approvedList.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    return approvedList.first.photoUrl;
  }

  void adminApproveProfile(String profileId) {
    final idx = _profiles.indexWhere((p) => p.id == profileId);
    if (idx != -1) {
      _profiles[idx] = _profiles[idx].copyWith(
        accountStatus: AccountStatus.approved,
        rejectionReason: null, // Clear rejection reason on approval
      );
      notifyListeners();
    }
  }

  void agentForwardProfile(String profileId) {
    final idx = _profiles.indexWhere((p) => p.id == profileId);
    if (idx != -1) {
      // Forward to central admin!
      _profiles[idx] = _profiles[idx].copyWith(
        accountStatus: AccountStatus.adminReview,
      );
      notifyListeners();
    }
  }

  void adminRejectProfile(String profileId, {String? reason}) {
    final idx = _profiles.indexWhere((p) => p.id == profileId);
    if (idx != -1) {
      _profiles[idx] = _profiles[idx].copyWith(
        accountStatus: AccountStatus.rejected,
        rejectionReason: reason,
      );
      notifyListeners();
    }
  }

  void resubmitProfile(String profileId) {
    final idx = _profiles.indexWhere((p) => p.id == profileId);
    if (idx != -1) {
      _profiles[idx] = _profiles[idx].copyWith(
        accountStatus: AccountStatus.pending,
        rejectionReason: null,
      );
      if (_currentUser?.id == profileId) {
        _currentUser = _profiles[idx];
      }
      notifyListeners();
    }
  }

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _currentUserFirestoreSub;

  void setupCurrentUserRealtimeSync(String userId) {
    _currentUserFirestoreSub?.cancel();
    if (userId.isEmpty) return;

    User? authUser;
    try {
      if (Firebase.apps.isNotEmpty) {
        authUser = FirebaseAuth.instance.currentUser;
      }
    } catch (_) {}

    // Check Hive cache first ONLY if it genuinely matches active user identity
    final cached = LocalCacheService.instance.getCachedUserProfile(userId);
    if (cached != null) {
      try {
        final profile = UserProfile.fromMap(cached);
        final identityOk = authUser == null ||
            SessionIdentityGuard.profileMatchesFirebaseUser(profile, authUser);
        if (identityOk) {
          syncProfileData(profile, allowAssignCurrentUser: true);
          debugPrint('[MockData] Current user loaded from LocalCacheService (0 reads)');
        }
      } catch (_) {}
    }

    // One-time cached read
    refreshCurrentUserProfile();
  }

  Future<void> refreshCurrentUserProfile() async {
    User? authUser;
    try {
      if (Firebase.apps.isNotEmpty) {
        authUser = FirebaseAuth.instance.currentUser;
      }
    } catch (_) {}

    if (authUser != null &&
        _currentUser != null &&
        !SessionIdentityGuard.profileMatchesFirebaseUser(_currentUser!, authUser)) {
      _currentUser = null;
      notifyListeners();
    }

    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
      authUser?.email ?? _currentUser?.email,
    );
    final uid = authUser?.uid ?? _currentUser?.id;
    final primaryLookupKey = SessionIdentityGuard.isRealUserEmail(cleanEmail)
        ? cleanEmail
        : uid;

    // Fast locked local cache restoration (strictly identity-verified)
    try {
      final locked = await LockedProfilePersistenceService.getLockedProfile(
        primaryLookupKey,
      );
      final lockedOk = locked != null &&
          (authUser == null ||
              SessionIdentityGuard.profileMatchesFirebaseUser(locked, authUser));
      if (lockedOk && (_currentUser == null || _currentUser!.name == 'അംഗം')) {
        _currentUser = locked;
        notifyListeners();
      }
    } catch (_) {}

    if (Firebase.apps.isNotEmpty &&
        ((uid != null && uid.isNotEmpty) ||
            SessionIdentityGuard.isRealUserEmail(cleanEmail))) {
      try {
        debugPrint('refreshCurrentUserProfile: Fetching current user profile...');
        final candidateDocIds = <String>{
          if (SessionIdentityGuard.isRealUserEmail(cleanEmail)) cleanEmail,
          if (uid != null && uid.isNotEmpty) uid,
        };

        if (SessionIdentityGuard.isRealUserEmail(cleanEmail)) {
          try {
            final lookupDoc = await FirebaseFirestore.instance
                .collection('email_lookup')
                .doc(cleanEmail)
                .get(const GetOptions(source: Source.serverAndCache));
            final mappedUid = lookupDoc.data()?['uid']?.toString().trim() ?? '';
            if (mappedUid.isNotEmpty) candidateDocIds.add(mappedUid);
          } catch (_) {}
        }

        for (final docId in candidateDocIds) {
          final doc = await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(docId)
              .get(const GetOptions(source: Source.serverAndCache));
          if (doc.exists && doc.data() != null) {
            final data = Map<String, dynamic>.from(doc.data()!);
            data['id'] = data['id'] ?? doc.id;
            if (!SessionIdentityGuard.profileMapMatchesIdentity(
              data,
              uid: uid,
              email: cleanEmail,
            )) {
              continue;
            }
            final updated = UserProfile.fromMap(data);
            updateCurrentUser(updated);
            await LocalCacheService.instance.cacheUserProfile(docId, data);
            if (SessionIdentityGuard.isRealUserEmail(cleanEmail)) {
              await LocalCacheService.instance.cacheUserProfile(cleanEmail, data);
            }
            debugPrint(
              'refreshCurrentUserProfile: Updated profile tier: ${updated.subscriptionTier}',
            );
            return;
          }
        }
      } catch (e) {
        debugPrint('refreshCurrentUserProfile error: $e');
      }
    }
  }

  void registerUser(UserProfile profile) {
    User? authUser;
    try {
      if (Firebase.apps.isNotEmpty) {
        authUser = FirebaseAuth.instance.currentUser;
      }
    } catch (_) {}
    if (authUser != null &&
        !SessionIdentityGuard.profileMatchesFirebaseUser(profile, authUser)) {
      return;
    }

    if (_currentUser != null &&
        (_currentUser!.id == profile.id ||
            (_currentUser!.email.isNotEmpty &&
                _currentUser!.email == profile.email))) {
      syncProfileData(profile, allowAssignCurrentUser: true);
    } else {
      _currentUser = profile;
      unawaited(DrawerProfileCache.instance.updateFromProfile(profile));
      setupCurrentUserRealtimeSync(profile.id);
      notifyListeners();
    }
  }

  void updateCurrentUser(UserProfile profile) {
    if (_currentUser != null && _currentUser!.id != profile.id) {
      _interactedProfileIds.clear();
    }
    if (_currentUser != null &&
        (_currentUser!.id == profile.id ||
            (_currentUser!.email.isNotEmpty &&
                _currentUser!.email == profile.email))) {
      final safeOldName = _currentUser!.name;
      final safeOldPhoto = getSafePhotoUrl(_currentUser);
      final safeOldPhotos = _currentUser!.additionalPhotos;

      final newName = profile.name;
      final newPhoto = getSafePhotoUrl(profile);
      final newPhotos = profile.additionalPhotos;

      final resolvedName = (newName.isNotEmpty && newName != 'അംഗം' && newName != 'Unknown')
          ? newName
          : safeOldName;
      final resolvedPhoto = newPhoto.isNotEmpty ? newPhoto : safeOldPhoto;
      final resolvedPhotos = newPhotos.isNotEmpty ? newPhotos : safeOldPhotos;

      profile = profile.copyWith(
        name: resolvedName,
        photoUrl: resolvedPhoto,
        additionalPhotos: resolvedPhotos,
      );
    }

    _currentUser = profile;
    unawaited(DrawerProfileCache.instance.updateFromProfile(profile));
    final idx = _profiles.indexWhere((p) => p.id == profile.id || (p.email.isNotEmpty && p.email == profile.email));
    if (idx != -1) {
      _profiles[idx] = profile;
    }
    notifyListeners();
  }

  bool _isProfilesSynced = false;
  bool get isProfilesSynced => _isProfilesSynced;

  List<String> _interactedProfileIds = [];
  List<String> get interactedProfileIds => _interactedProfileIds;

  DocumentSnapshot? _lastFirestoreProfileDoc;

  Future<void> syncProfilesFromDatabase({
    int limit = 15,
    int offset = 0,
    bool forceRefresh = false,
  }) async {
    try {
      // 1. If not forcing refresh and initial page already has data, use cached data (0 reads)
      if (!forceRefresh && offset == 0 && _profiles.isNotEmpty) {
        debugPrint('[MockData] Using in-memory/cached profiles (${_profiles.length}). Skipped Firestore read.');
        return;
      }

      final me = _currentUser;
      if (offset == 0) {
        _lastFirestoreProfileDoc = null;
      }

      if (me != null) {
        // Fetch matches with limit and serverAndCache
        try {
          final matchesSnap = await FirebaseFirestore.instance
              .collection('matches')
              .where('sender_id', isEqualTo: me.id)
              .limit(50)
              .get(const GetOptions(source: Source.serverAndCache));

          _interactedProfileIds = matchesSnap.docs
              .map((m) => m.data()['receiver_id']?.toString() ?? '')
              .where((id) => id.isNotEmpty)
              .toList();
        } catch (_) {}
      }

      List<UserProfile> dbProfiles = [];
      final getOptions = forceRefresh
          ? const GetOptions(source: Source.server)
          : const GetOptions(source: Source.serverAndCache);

      // 2. Query only approved profiles from Firestore users collection
      try {
        Query firestoreQuery = FirebaseFirestore.instance
            .collection('public_profiles')
            .where('status', isEqualTo: 'approved')
            .limit(limit);

        if (_lastFirestoreProfileDoc != null) {
          firestoreQuery =
              firestoreQuery.startAfterDocument(_lastFirestoreProfileDoc!);
        }

        QuerySnapshot firestoreSnap;
        try {
          firestoreSnap = await firestoreQuery.get(getOptions);
        } catch (_) {
          firestoreSnap = await firestoreQuery.get(const GetOptions(source: Source.cache));
        }

        if (firestoreSnap.docs.isNotEmpty) {
          _lastFirestoreProfileDoc = firestoreSnap.docs.last;
          for (final doc in firestoreSnap.docs) {
            try {
              final data = Map<String, dynamic>.from(doc.data() as Map);
              data['id'] = data['id'] ?? doc.id;
              final resolvedPhoto = getOrCreatePhotoUrl(data, id: data['id']?.toString());
              if (resolvedPhoto.isNotEmpty) {
                data['photo_url'] = resolvedPhoto;
                data['photoUrl'] = resolvedPhoto;
                data['imageUrl'] = resolvedPhoto;
                data['image_url'] = resolvedPhoto;
              }
              final p = UserProfile.fromMap(data);
              final bool isDeleted = LocalCacheService.instance.isProfileDeleted(doc.id) ||
                  LocalCacheService.instance.isProfileDeleted(p.id) ||
                  (data['status']?.toString().toUpperCase() == 'DELETED') ||
                  (data['is_deleted'] == true) ||
                  (p.accountStatus.name.toLowerCase() == 'deleted');

              // Strict Admin Approval restriction: approval_status/status == 'approved' or isApproved == true
              final String docStatus = (data['approval_status'] ??
                      data['approvalStatus'] ??
                      data['verification_status'] ??
                      data['verificationStatus'] ??
                      data['status'] ??
                      p.status)
                  .toString()
                  .toLowerCase();
              final bool isApprovedProfile = (docStatus == 'approved' ||
                      docStatus == 'verified' ||
                      docStatus == 'active' ||
                      docStatus == 'live') ||
                  data['isApproved'] == true ||
                  data['is_approved'] == true ||
                  p.isApproved ||
                  p.accountStatus == AccountStatus.approved;

              if (!isDeleted &&
                  isApprovedProfile &&
                  p.hasMandatoryDetails &&
                  p.hasMandatoryDetails &&
                  p.role.toLowerCase() != 'admin' &&
                  p.role.toLowerCase() != 'super_admin') {
                if (me == null || p.gender != me.gender) {
                  dbProfiles.add(p);
                }
              }
            } catch (_) {}
          }
        }
      } catch (fe) {
        debugPrint('[MockData] Firestore sync profiles notice: $fe');
      }

      // 3. Fallback to kurichiyar_profiles collection (only approved profiles)
      if (dbProfiles.isEmpty) {
        try {
          QuerySnapshot profSnap;
          try {
            profSnap = await FirebaseFirestore.instance
                .collection('public_profiles')
                .where('status', isEqualTo: 'approved')
                .limit(limit)
                .get(getOptions);
          } catch (_) {
            profSnap = await FirebaseFirestore.instance
                .collection('public_profiles')
                .where('status', isEqualTo: 'approved')
                .limit(limit)
                .get(const GetOptions(source: Source.cache));
          }

          for (final doc in profSnap.docs) {
            try {
              final data = Map<String, dynamic>.from(doc.data() as Map);
              data['id'] = data['id'] ?? doc.id;
              final resolvedPhoto = getOrCreatePhotoUrl(data, id: data['id']?.toString());
              if (resolvedPhoto.isNotEmpty) {
                data['photo_url'] = resolvedPhoto;
                data['photoUrl'] = resolvedPhoto;
                data['imageUrl'] = resolvedPhoto;
                data['image_url'] = resolvedPhoto;
              }
              final p = UserProfile.fromMap(data);
              final bool isDeleted = LocalCacheService.instance.isProfileDeleted(doc.id) ||
                  LocalCacheService.instance.isProfileDeleted(p.id) ||
                  (data['status']?.toString().toUpperCase() == 'DELETED') ||
                  (data['is_deleted'] == true) ||
                  (p.accountStatus.name.toLowerCase() == 'deleted');

              // Strict Admin Approval restriction: approval_status/status == 'approved' or isApproved == true
              final String docStatus = (data['approval_status'] ??
                      data['approvalStatus'] ??
                      data['verification_status'] ??
                      data['verificationStatus'] ??
                      data['status'] ??
                      p.status)
                  .toString()
                  .toLowerCase();
              final bool isApprovedProfile = (docStatus == 'approved' ||
                      docStatus == 'verified' ||
                      docStatus == 'active' ||
                      docStatus == 'live') ||
                  data['isApproved'] == true ||
                  data['is_approved'] == true ||
                  p.isApproved ||
                  p.accountStatus == AccountStatus.approved;

              if (!isDeleted &&
                  isApprovedProfile &&
                  p.role.toLowerCase() != 'admin' &&
                  p.role.toLowerCase() != 'super_admin') {
                if (me == null || p.gender != me.gender) {
                  dbProfiles.add(p);
                }
              }
            } catch (_) {}
          }
        } catch (_) {}
      }

      final deletedIds = LocalCacheService.instance.getDeletedProfileIds();
      dbProfiles.removeWhere((p) => deletedIds.contains(p.id));

      if (dbProfiles.isNotEmpty) {
        // Cache fetched profiles locally in Hive
        final maps = dbProfiles.map((p) => p.toMap()).toList();
        LocalCacheService.instance.cacheProfilesList(maps);

        if (offset == 0) {
          _profiles = dbProfiles;
        } else {
          // Merge avoiding duplicates
          final existingIds = _profiles.map((p) => p.id).toSet();
          _profiles.addAll(
            dbProfiles.where((p) => !existingIds.contains(p.id)),
          );
        }
        _profiles.removeWhere((p) => deletedIds.contains(p.id));
        _isProfilesSynced = true;
        notifyListeners();
      } else if (_profiles.isEmpty) {
        final cachedList = LocalCacheService.instance.getCachedProfilesList(allowExpiredFallback: true);
        if (cachedList.isNotEmpty) {
          final loadedCached = <UserProfile>[];
          for (final row in cachedList) {
            try {
              final p = UserProfile.fromMap(row);
              if (me == null || p.gender != me.gender) {
                loadedCached.add(p);
              }
            } catch (_) {}
          }
          if (loadedCached.isNotEmpty) {
            loadedCached.removeWhere((p) => deletedIds.contains(p.id));
            _profiles = loadedCached;
            _isProfilesSynced = true;
            notifyListeners();
          }
        }
      }
    } catch (e) {
      debugPrint('Failed to sync profiles from database: $e');
      if (_profiles.isEmpty) {
        final cachedList = LocalCacheService.instance.getCachedProfilesList(allowExpiredFallback: true);
        if (cachedList.isNotEmpty) {
          final loadedCached = <UserProfile>[];
          for (final row in cachedList) {
            try {
              loadedCached.add(UserProfile.fromMap(row));
            } catch (_) {}
          }
          if (loadedCached.isNotEmpty) {
            _profiles = loadedCached;
            _isProfilesSynced = true;
            notifyListeners();
          }
        }
      }
    }
  }

  Future<void> logout({bool signOutFirebase = true}) async {
    _currentUserFirestoreSub?.cancel();
    _storiesSub?.cancel();
    _globalProfilesSub?.cancel();
    _currentUser = null;
    _profiles.clear();
    _interactedProfileIds.clear();
    _isProfilesSynced = false;
    notifyListeners();
    MainScreenAccessGuard.clearSessionVerified();
    await DrawerProfileCache.instance.clear();
    await SessionIdentityGuard.clearSessionPreferences();
    await LocalCacheService.instance.clearAllProfileCaches();
    if (signOutFirebase) {
      try {
        if (Firebase.apps.isNotEmpty) {
          await FirebaseAuth.instance.signOut().timeout(
            const Duration(seconds: 3),
          );
        }
      } catch (e) {
        debugPrint('Firebase sign out timeout/error: $e');
      }
    }
  }

  /// Completely resets all in-memory mock and cached state for production release.
  void resetAllData() {
    _currentUserFirestoreSub?.cancel();
    _storiesSub?.cancel();
    _globalProfilesSub?.cancel();
    _currentUser = null;
    _profiles.clear();
    _statusPosts.clear();
    _tharavadStories.clear();
    _history.clear();
    _announcements.clear();
    _agreements.clear();
    _notifications.clear();
    _chats.clear();
    _postReports.clear();
    _clanPhotoSubmissions.clear();
    _interactedProfileIds.clear();
    _isProfilesSynced = false;
    notifyListeners();
  }

  Future<void> activateSubscription(
    SubscriptionTier tier, {
    String? planTierName,
    int? durationMonths,
  }) async {
    // Payment SDK success is client-controlled; only a server entitlement may
    // update local premium state. The arguments are presentation-only.
    await syncUserSubscriptionFromFirestore();
  }

  /// Records that the current user has viewed [targetProfileId] in full.
  /// Idempotent — re-viewing same profile does not consume another view slot.
  void consumeProfileView(String targetProfileId) {
    if (_currentUser == null) return;

    // 1. Update current user's viewed list
    _currentUser = SubscriptionService.instance.consumeView(
      _currentUser!,
      targetProfileId,
    );

    // If viewer has active Stealth Mode, do not record visitor for target user!
    if (_currentUser!.isStealthActiveMode) {
      notifyListeners();
      return;
    }

    // 2. Record visitor for the target user
    final targetIdx = _profiles.indexWhere((p) => p.id == targetProfileId);
    if (targetIdx != -1) {
      final target = _profiles[targetIdx];

      // Don't record multiple visits from same person in a short time if preferred,
      // but here we just add it to the list.
      final visitor = ProfileVisitor(
        visitorId: _currentUser!.id,
        visitorName: _currentUser!.name,
        visitorPhotoUrl: _currentUser!.photoUrl,
        visitorClanId: _currentUser!.fatherClanId,
        visitedAt: DateTime.now(),
      );

      final updatedVisitors = [visitor, ...target.visitors];
      _profiles[targetIdx] = target.copyWith(visitors: updatedVisitors);

      // Persist to Firestore
      _persistVisitor(targetProfileId, visitor);
    }

    notifyListeners();
  }

  Future<void> _persistVisitor(
    String targetUserId,
    ProfileVisitor visitor,
  ) async {
    if (_currentUser?.isStealthActiveMode == true) return;
    try {
      await FirebaseFirestore.instance.collection('visitors').add({
        'viewer_id': visitor.visitorId,
        'viewed_id': targetUserId,
        'visitor_name': visitor.visitorName,
        'visitor_clan_id': visitor.visitorClanId,
        'visitor_photo_url': visitor.visitorPhotoUrl,
        'created_at': FieldValue.serverTimestamp(),
      });
      debugPrint('Persisted profile view to visitors collection.');
    } catch (e) {
      debugPrint('Failed to persist visitor: $e');
    }
  }

  /// Toggles favorite status. For testing purposes, set simulateMutualMatch
  /// to true to simulate the target profile also liking the user back.
  void toggleFavorite(String profileId, {bool simulateMutualMatch = false}) {
    if (_currentUser != null) {
      final favs = List<String>.from(_currentUser!.favoriteProfileIds);
      if (favs.contains(profileId)) {
        favs.remove(profileId);
      } else {
        favs.add(profileId);
      }
      _currentUser = _currentUser!.copyWith(favoriteProfileIds: favs);

      // MOCK: Simulate mutual match if requested
      if (simulateMutualMatch && favs.contains(profileId)) {
        // Find target
        final targetIdx = _profiles.indexWhere((p) => p.id == profileId);
        if (targetIdx != -1) {
          final target = _profiles[targetIdx];
          final targetFavs = List<String>.from(target.favoriteProfileIds);
          if (!targetFavs.contains(_currentUser!.id)) {
            targetFavs.add(_currentUser!.id);
            _profiles[targetIdx] = target.copyWith(
              favoriteProfileIds: targetFavs,
            );
          }
        }
      }

      notifyListeners();
    }
  }

  void recordMutualAgreement(String targetProfileId) {
    if (_currentUser == null) return;

    final agreed = List<String>.from(_currentUser!.agreedMutualMatches);
    if (!agreed.contains(targetProfileId)) {
      agreed.add(targetProfileId);
      _currentUser = _currentUser!.copyWith(agreedMutualMatches: agreed);

      // Update target profile as well
      final targetIdx = _profiles.indexWhere((p) => p.id == targetProfileId);
      if (targetIdx != -1) {
        final target = _profiles[targetIdx];
        final targetAgreed = List<String>.from(target.agreedMutualMatches);
        if (!targetAgreed.contains(_currentUser!.id)) {
          targetAgreed.add(_currentUser!.id);
          _profiles[targetIdx] = target.copyWith(
            agreedMutualMatches: targetAgreed,
          );
        }
      }

      MatchStatusSecurityService.recordMutualAcceptedInFirestore(
        currentUserId: _currentUser!.id,
        targetProfileId: targetProfileId,
      );

      notifyListeners();
    }
  }

  void addProfilePhoto(String photoPath) {
    if (_currentUser != null) {
      final updatedPhotos = List<String>.from(_currentUser!.additionalPhotos)
        ..add(photoPath);
      _currentUser = _currentUser!.copyWith(additionalPhotos: updatedPhotos);

      final idx = _profiles.indexWhere((p) => p.id == _currentUser!.id);
      if (idx != -1) {
        _profiles[idx] = _currentUser!;
      }
      notifyListeners();
    }
  }

  void updateAccountStatus(AccountStatus status) {
    if (_currentUser != null) {
      _currentUser = _currentUser!.copyWith(accountStatus: status);
      final idx = _profiles.indexWhere((p) => p.id == _currentUser!.id);
      if (idx != -1) {
        _profiles[idx] = _currentUser!;
      }
      notifyListeners();
    }
  }

  void updateProfileStatus(ProfileStatus status) {
    if (_currentUser != null) {
      _currentUser = _currentUser!.copyWith(profileStatus: status);
      final idx = _profiles.indexWhere((p) => p.id == _currentUser!.id);
      if (idx != -1) {
        _profiles[idx] = _currentUser!;
      }
      notifyListeners();
    }
  }

  void sendMessage(String profileId, String text, bool sentByMe) {
    if (!_chats.containsKey(profileId)) {
      _chats[profileId] = [];
    }
    _chats[profileId]!.add({
      'text': ChatFilter.filter(text),
      'isMe': sentByMe,
      'time': DateTime.now(),
    });
    notifyListeners();
  }

  void approveProfile(String profileId) {
    final idx = _profiles.indexWhere((p) => p.id == profileId);
    if (idx != -1) {
      _profiles[idx] = _profiles[idx].copyWith(
        accountStatus: AccountStatus.approved,
      );
      notifyListeners();
    }
  }

  void createStatusPost(
    String content,
    int selectedClanId, {
    String? videoUrl,
    int? videoDuration,
    String? feedPhotoUrl,
    String? feedAudioUrl,
    String? backgroundColor,
    String? textColor,
    PostType? type,
  }) {
    if (_currentUser == null) return;

    PostType postType = type ?? PostType.text;
    if (type == null) {
      if (videoUrl != null) postType = PostType.video;
      if (feedPhotoUrl != null) postType = PostType.photo;
      if (feedAudioUrl != null) postType = PostType.audio;
    }

    final newPost = StatusPost(
      id: '${DateTime.now().millisecondsSinceEpoch}',
      creatorId: _currentUser!.id,
      clanId: selectedClanId,
      content: ChatFilter.filter(content),
      createdAt: DateTime.now(),
      likes: [],
      views: [],
      videoUrl: videoUrl,
      videoDuration: videoDuration,
      feedPhotoUrl: feedPhotoUrl,
      feedAudioUrl: feedAudioUrl,
      postType: postType,
      backgroundColor: backgroundColor,
      textColor: textColor,
    );

    // Optimistic update
    _statusPosts.insert(0, newPost);
    notifyListeners();

    // Persist to Firestore
    StatusService.instance.createStatus(newPost).catchError((e) {
      debugPrint('Failed to persist status: $e');
    });
  }

  void viewStatusPost(String postId, UserProfile viewer) {
    final idx = _statusPosts.indexWhere((p) => p.id == postId);
    if (idx == -1) return;
    final post = _statusPosts[idx];
    if (post.creatorId == viewer.id) return;

    final viewerIdHash = viewer.id;
    final alreadyViewed = post.views.any((v) => v.viewerIdHash == viewerIdHash);
    if (alreadyViewed) return;

    final viewRecord = ViewRecord(
      viewerIdHash: viewerIdHash,
      viewerClanId: viewer.fatherClanId,
      viewerGender: viewer.gender,
      viewerAge: viewer.age,
      viewerRegion: viewer.region,
      viewedAt: DateTime.now(),
    );

    _statusPosts[idx] = post.copyWith(views: [...post.views, viewRecord]);
    notifyListeners();

    // Persist to Firestore
    StatusService.instance.recordView(postId, viewRecord);
  }

  void toggleLikeStatusPost(String postId, String userId) {
    final idx = _statusPosts.indexWhere((p) => p.id == postId);
    if (idx == -1) return;
    final post = _statusPosts[idx];
    final likes = List<String>.from(post.likes);

    // Persist to Firestore
    StatusService.instance.toggleLike(postId, userId, likes);

    if (likes.contains(userId)) {
      likes.remove(userId);
    } else {
      likes.add(userId);
    }
    _statusPosts[idx] = post.copyWith(likes: likes);
    notifyListeners();
  }

  // 6. Text Status with Background Color
}
