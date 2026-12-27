import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/backend/canonical_identity.dart';
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import '../../core/services/verified_entitlement_registry.dart';
import '../../core/services/global_features_service.dart';
import '../../core/services/admob_service.dart';
import '../../core/services/matching_service.dart';
import '../../core/security/window_security_service.dart';
import '../../core/security/guest_security_service.dart';
import '../../core/services/match_status_security_service.dart';
import '../../core/services/local_cache_service.dart';
import '../../main.dart';
import 'widgets/profile_header_widget.dart';
import 'widgets/profile_family_widget.dart';
import 'widgets/profile_info_grid_widget.dart';
import 'widgets/profile_preferences_widget.dart';
import 'widgets/profile_actions_widget.dart';
import 'widgets/clan_vouch_card_widget.dart';
import 'widgets/marriage_compatibility_card_widget.dart';
import '../../core/widgets/matrimony_loading_screen.dart';
import '../../core/widgets/clan_display_widget.dart';
import '../clan_feed/tharavadu_list.dart';

class ProfileDetailPage extends StatefulWidget {
  final String profileId;
  const ProfileDetailPage({super.key, required this.profileId});
  @override
  State<ProfileDetailPage> createState() => _ProfileDetailPageState();
}

class _ProfileDetailPageState extends State<ProfileDetailPage> with RouteAware {
  UserProfile? _profile;
  Map<String, dynamic>? _rawProfileData;
  bool _loading = true,
      _isPhoneRevealed = false,
      _isShortlisted = false,
      _isMutualMatch = false;
  String? _error, _actionFetchError;
  int _actionRowsFetched = 0;
  final List<String> _profileMappingErrors = [];

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _checkScreenshotSecurity();
    _syncViewerSubscriptionState();
    _listenToMutualMatchRealtime();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final modalRoute = ModalRoute.of(context);
      if (modalRoute is PageRoute) {
        globalRouteObserver.subscribe(this, modalRoute);
      }
    });
  }

  Future<void> _syncViewerSubscriptionState() async {
    final me = MockData().currentUser;
    if (me != null && me.id.isNotEmpty && me.id != 'guest') {
      await MockData().syncUserSubscriptionFromFirestore(me.id);
    }
  }

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSecuritySubscription;
  StreamSubscription? _mutualMatchSub1;
  StreamSubscription? _mutualMatchSub2;

  @override
  void dispose() {
    _profileSecuritySubscription?.cancel();
    _profileSecuritySubscription = null;
    _mutualMatchSub1?.cancel();
    _mutualMatchSub2?.cancel();
    WindowSecurityService.reapplyCurrentUserSecurity();
    globalRouteObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPushNext() {
    _profileSecuritySubscription?.pause();
    WindowSecurityService.reapplyCurrentUserSecurity();
  }

  @override
  void didPopNext() {
    _profileSecuritySubscription?.resume();
    _checkScreenshotSecurity();
  }

  Future<void> _checkScreenshotSecurity() async {
    // 1. Identify whether the current viewer is a Guest (unauthenticated / anonymous).
    final isViewerGuest = GuestSecurityService.isGuest(MockData().currentUser);

    // 2. Screenshot Restriction for Guests:
    // If the user is a Guest, NEVER allow screenshots under any circumstance
    if (isViewerGuest) {
      debugPrint('[Security] Viewer is GUEST. Strictly ENFORCING FLAG_SECURE across profile detail.');
      await FlutterWindowManager.addFlags(FlutterWindowManager.FLAG_SECURE);
      return;
    }

    // 3. Conditional Profile View Override for Authenticated Users:
    // Read the target profile's security setting using cache first to save quota
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.profileId)
          .get(const GetOptions(source: Source.serverAndCache));
      final data = snapshot.data();
      bool allowScreenshot = false;
      if (data != null) {
        if (data.containsKey('allow_screenshot')) {
          allowScreenshot = data['allow_screenshot'] == true;
        } else if (data.containsKey('screenshot_blocked')) {
          allowScreenshot = data['screenshot_blocked'] == false;
        } else if (data.containsKey('allowScreenshot')) {
          allowScreenshot = data['allowScreenshot'] == true;
        }
      }

      if (allowScreenshot) {
        debugPrint('[Security] allow_screenshot == true for ${widget.profileId}. Clearing FLAG_SECURE.');
        await FlutterWindowManager.clearFlags(FlutterWindowManager.FLAG_SECURE);
      } else {
        debugPrint('[Security] allow_screenshot is FALSE or NULL for ${widget.profileId}. Adding FLAG_SECURE.');
        await FlutterWindowManager.addFlags(FlutterWindowManager.FLAG_SECURE);
      }
    } catch (e) {
      debugPrint('[Security] Error checking profile screenshot security: $e');
    }
  }

  Future<void> _loadProfile() async {
    _actionFetchError = null;
    _profileMappingErrors.clear();

    // Check cached mock / memory / local disk profile first to avoid blank screen
    UserProfile? initialCached;
    final memCached = MockData().profiles.firstWhere(
      (p) => p.id == widget.profileId,
      orElse: () => UserProfile.guest(),
    );
    if (memCached.id.isNotEmpty && memCached.id != 'guest') {
      initialCached = memCached;
    } else {
      final hiveCached = LocalCacheService.instance.getCachedUserProfile(widget.profileId, allowExpiredFallback: true);
      if (hiveCached != null) {
        try {
          initialCached = UserProfile.fromMap(hiveCached);
        } catch (_) {}
      }
    }

    if (initialCached != null && initialCached.id.isNotEmpty && initialCached.id != 'guest') {
      if (mounted) {
        setState(() {
          _profile = initialCached;
          _rawProfileData = initialCached!.toMap();
          _actionRowsFetched = 1;
          _loading = false;
        });
      }
    }

    try {
      // Public profile IDs resolve to the server-generated, contact-free view.
      DocumentSnapshot<Map<String, dynamic>>? kpDoc;
      bool isPublicView = false;
      try {
        final publicDoc = await FirebaseFirestore.instance
            .collection('public_profiles')
            .doc(widget.profileId)
            .get(const GetOptions(source: Source.serverAndCache));
        if (publicDoc.exists) {
          kpDoc = publicDoc;
          isPublicView = true;
        }
      } catch (e) {
        debugPrint('Public profile fetch error: $e');
      }
      if (!isPublicView) try {
        kpDoc = await FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .doc(widget.profileId)
            .get(const GetOptions(source: Source.serverAndCache));
        if (!kpDoc.exists) {
          final querySnap = await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .where(Filter.or(
                Filter('uid', isEqualTo: widget.profileId),
                Filter('id', isEqualTo: widget.profileId),
                Filter('user_id', isEqualTo: widget.profileId),
              ))
              .limit(1)
              .get(const GetOptions(source: Source.serverAndCache));
          if (querySnap.docs.isNotEmpty) {
            kpDoc = querySnap.docs.first;
          }
        }
      } catch (e) {
        debugPrint('Optional kurichiyar_profiles fetch error: $e');
      }

      // 2. Fetch from users collection to merge any additional registered data (with fallback query)
      DocumentSnapshot<Map<String, dynamic>>? userDoc;
      if (!isPublicView) try {
        userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.profileId)
            .get(const GetOptions(source: Source.serverAndCache));
        if (!userDoc.exists) {
          final userQuery = await FirebaseFirestore.instance
              .collection('users')
              .where(Filter.or(
                Filter('uid', isEqualTo: widget.profileId),
                Filter('id', isEqualTo: widget.profileId),
                Filter('user_id', isEqualTo: widget.profileId),
              ))
              .limit(1)
              .get();
          if (userQuery.docs.isNotEmpty) {
            userDoc = userQuery.docs.first;
          }
        }
      } catch (e) {
        debugPrint('Optional users doc fetch failed: $e');
      }

      Map<String, dynamic> merged = {};
      if (userDoc != null && userDoc.exists && userDoc.data() != null) {
        merged.addAll(userDoc.data()!);
      }
      if (kpDoc != null && kpDoc.exists && kpDoc.data() != null) {
        final kpData = kpDoc.data()!;
        kpData.forEach((key, val) {
          // If existing value in merged is non-empty, do not overwrite with null or empty string
          if (val == null || val.toString().trim().isEmpty) {
            if (!merged.containsKey(key) || merged[key] == null) {
              merged[key] = val;
            }
          } else {
            merged[key] = val;
          }
        });
      }

      // Never log raw profile payloads containing sensitive documents or IDs.

      // Cross-populate sub-tharavad and house-name separately so house-name is never forced into sub-tharavad
      final candidateHouseName = merged['house_name'] ??
          merged['houseName'] ??
          merged['family_house_name'] ??
          merged['familyHouseName'];

      final String? houseStrLower = candidateHouseName?.toString().trim().toLowerCase();

      dynamic extractSubTharavad() {
        final List<dynamic> candidates = [
          merged['mother_sub_taravad'],
          merged['mother_sub_tharavad'],
          merged['mother_sub_tharavadu'],
          merged['mother_sub_name'],
          merged['motherSubTharavad'],
          merged['motherSubName'],
          merged['sub_tharavad'],
          merged['sub_tharavadu'],
          merged['subTharavad'],
          merged['subTharavadu'],
          merged['tharavadu_sub_name'],
          merged['tharavad_sub_name'],
          merged['tharavaduSubName'],
          merged['sub_taravad'],
          merged['sub_taravadu'],
          merged['sub_name'],
          merged['subName'],
          merged['sub_clan'],
          merged['subClan'],
          merged['sub_clan_name'],
          merged['sub_branch'],
          merged['subBranch'],
          merged['branch_name'],
          merged['branch'],
          merged['shakha'],
          merged['sakha'],
          merged['sub_shakha'],
          merged['subShakha'],
          merged['father_sub_taravad'],
          merged['father_sub_tharavad'],
          merged['father_sub_name'],
        ];

        for (final m in [merged['lineage_details'], merged['lineageDetails'], merged['lineage']]) {
          if (m is Map) {
            candidates.addAll([
              m['sub_name'],
              m['subName'],
              m['sub_tharavad'],
              m['subTharavad'],
              m['mother_sub_taravad'],
              m['mother_sub_tharavad'],
              m['mother_sub_name'],
              m['motherSubTharavad'],
              m['motherSubName'],
              m['tharavadu_sub_name'],
              m['tharavad_sub_name'],
              m['branch'],
              m['branch_name'],
              m['shakha'],
              m['sakha'],
            ]);
          }
        }

        for (final c in candidates) {
          if (c == null) continue;
          final s = c.toString().trim();
          final sLower = s.toLowerCase();
          if (s.isNotEmpty &&
              sLower != 'null' &&
              sLower != 'unknown' &&
              sLower != 'none' &&
              sLower != 'n/a' &&
              sLower != 'nil' &&
              (houseStrLower == null || houseStrLower.isEmpty || sLower != houseStrLower)) {
            return s;
          }
        }

        // Try extracting sub-branch if Tharavadu contains parentheses e.g. "മുട്ടിൽ (കോട്ടയം)"
        final rawTh = (merged['taravad'] ?? merged['tharavadu'] ?? merged['mother_tharavadu'])?.toString().trim();
        if (rawTh != null && rawTh.isNotEmpty) {
          final parenMatch = RegExp(r'\(([^)]+)\)').firstMatch(rawTh);
          if (parenMatch != null) {
            final inside = parenMatch.group(1)?.trim();
            if (inside != null &&
                inside.isNotEmpty &&
                inside != 'പന്തി' &&
                inside != 'ബന്ധു' &&
                (houseStrLower == null || houseStrLower.isEmpty || inside.toLowerCase() != houseStrLower)) {
              return inside;
            }
          }
        }
        return null;
      }

      final candidateSubTharavad = extractSubTharavad();

      if (candidateSubTharavad != null && candidateSubTharavad.toString().trim().isNotEmpty) {
        final subStr = candidateSubTharavad.toString().trim();
        merged['sub_name'] = merged['sub_name'] ?? subStr;
        merged['sub_tharavad'] = merged['sub_tharavad'] ?? subStr;
        merged['mother_sub_tharavad'] = merged['mother_sub_tharavad'] ?? subStr;
      }

      if (candidateHouseName != null && candidateHouseName.toString().trim().isNotEmpty) {
        final houseStr = candidateHouseName.toString().trim();
        merged['house_name'] = merged['house_name'] ?? houseStr;
        merged['houseName'] = merged['houseName'] ?? houseStr;

        // Ensure house name is never erroneously retained as a sub-name / sub-tharavad
        final houseLower = houseStr.toLowerCase();
        if (merged['sub_name']?.toString().trim().toLowerCase() == houseLower) {
          merged.remove('sub_name');
        }
        if (merged['subName']?.toString().trim().toLowerCase() == houseLower) {
          merged.remove('subName');
        }
        if (merged['sub_tharavad']?.toString().trim().toLowerCase() == houseLower) {
          merged.remove('sub_tharavad');
        }
        if (merged['subTharavad']?.toString().trim().toLowerCase() == houseLower) {
          merged.remove('subTharavad');
        }
        if (merged['mother_sub_tharavad']?.toString().trim().toLowerCase() == houseLower) {
          merged.remove('mother_sub_tharavad');
        }
      }

      if (merged.isNotEmpty) {
        final canonicalId = CanonicalIdentity.resolveEmailUid(
          email: merged['email']?.toString(),
          fallbackUid: widget.profileId,
          rawData: merged,
        );
        if (CanonicalIdentity.isRealEmail(canonicalId)) {
          if ((merged['auth_uid'] ?? '').toString().trim().isEmpty &&
              widget.profileId.trim().isNotEmpty &&
              widget.profileId.trim() != canonicalId &&
              !CanonicalIdentity.isRealEmail(widget.profileId)) {
            merged['auth_uid'] = widget.profileId.trim();
          }
          merged['id'] = canonicalId;
          merged['uid'] = canonicalId;
          merged['user_id'] = canonicalId;
          merged['email_uid'] = canonicalId;
        } else {
          merged['id'] = widget.profileId;
        }
        _rawProfileData = Map<String, dynamic>.from(merged);
        final loadedProfile = UserProfile.fromMap(merged);
        _actionRowsFetched = 1;

        if (mounted) {
          setState(() {
            _profile = loadedProfile;
            _loading = false;
          });
        }

        // Keep local cache in sync so other screens receive comprehensive data
        unawaited(
          LocalCacheService.instance.cacheUserProfile(loadedProfile.id, merged),
        );
        if (loadedProfile.id != widget.profileId) {
          unawaited(
            LocalCacheService.instance.cacheUserProfile(widget.profileId, merged),
          );
        }
        final idx = MockData().profiles.indexWhere(
              (p) => p.id == loadedProfile.id || p.id == widget.profileId,
            );
        if (idx != -1) {
          MockData().profiles[idx] = loadedProfile;
        } else {
          MockData().profiles.add(loadedProfile);
        }
      } else if (initialCached != null && initialCached.id.isNotEmpty && initialCached.id != 'guest') {
        // Fallback to cache if Firestore doc doesn't exist
        _actionRowsFetched = 1;
        if (mounted) {
          setState(() {
            _profile = initialCached;
            _rawProfileData = initialCached!.toMap();
            _loading = false;
          });
        }
      } else {
        final hiveCached = LocalCacheService.instance.getCachedUserProfile(widget.profileId, allowExpiredFallback: true);
        if (hiveCached != null) {
          final profile = UserProfile.fromMap(hiveCached);
          _actionRowsFetched = 1;
          if (mounted) {
            setState(() {
              _profile = profile;
              _rawProfileData = hiveCached;
              _loading = false;
            });
          }
        } else if (mounted) {
          setState(() {
            _error = 'Profile not found';
            _loading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading complete profile: $e');
      if (initialCached != null && initialCached.id.isNotEmpty && initialCached.id != 'guest') {
        _actionRowsFetched = 1;
        if (mounted) {
          setState(() {
            _profile = initialCached;
            _loading = false;
          });
        }
      } else {
        final hiveCached = LocalCacheService.instance.getCachedUserProfile(widget.profileId, allowExpiredFallback: true);
        if (hiveCached != null) {
          final profile = UserProfile.fromMap(hiveCached);
          _actionRowsFetched = 1;
          if (mounted) {
            setState(() {
              _profile = profile;
              _rawProfileData = hiveCached;
              _loading = false;
            });
          }
        } else if (mounted) {
          setState(() {
            _actionFetchError = e.toString();
            _error = e.toString();
            _loading = false;
          });
        }
      }
    }
    _checkMutualMatchStatus();
  }

  Future<void> _checkMutualMatchStatus() async {
    final me = MockData().currentUser;
    if (me == null || GuestSecurityService.isGuest(me)) {
      if (mounted) setState(() => _isMutualMatch = false);
      return;
    }

    try {
      final isMutual = await MatchStatusSecurityService.isMutualAcceptedWithApproval(
        currentUserId: me.id,
        targetProfileId: widget.profileId,
        currentUser: me,
      );
      if (mounted) {
        setState(() => _isMutualMatch = isMutual);
      }
    } catch (_) {}
  }

  void _listenToMutualMatchRealtime() {
    final me = MockData().currentUser;
    if (me == null || GuestSecurityService.isGuest(me)) return;

    _mutualMatchSub1?.cancel();
    _mutualMatchSub1 = FirebaseFirestore.instance
        .collection('profile_interests')
        .doc('${me.id}_${widget.profileId}')
        .snapshots()
        .listen((_) => _checkMutualMatchStatus());

    _mutualMatchSub2?.cancel();
    _mutualMatchSub2 = FirebaseFirestore.instance
        .collection('profile_interests')
        .doc('${widget.profileId}_${me.id}')
        .snapshots()
        .listen((_) => _checkMutualMatchStatus());
  }

  int _clanAdsWatched = 0;

  void _onWatchClanAd() {
    AdMobService.instance.showRewardedAd(
      onUserEarnedReward: () {
        if (!mounted) return;
        setState(() {
          _clanAdsWatched++;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _clanAdsWatched >= 3
                  ? '🎉 തറവാട് വിവരങ്ങൾ അൺലോക്ക് ചെയ്തു!'
                  : 'പരസ്യം കണ്ടു ($_clanAdsWatched/3). ഇനിയും ${3 - _clanAdsWatched} പരസ്യങ്ങൾ ബാക്കി.',
            ),
            backgroundColor: _clanAdsWatched >= 3 ? Colors.green : Colors.blue,
          ),
        );
      },
    );
  }

  void _showUpgradeDialog() {
    Navigator.pushNamed(context, '/subscriptions');
  }

  String? get _subName {
    final profile = _profile;
    final rawProfileData = _rawProfileData;

    // Collect all house name variants to strictly exclude them from being used as a sub-name
    final Set<String> houseNames = {};
    void addHouse(dynamic val) {
      if (val != null) {
        final s = val.toString().trim();
        if (s.isNotEmpty) houseNames.add(s.toLowerCase());
      }
    }
    addHouse(profile?.houseName);
    addHouse(profile?.familyDetails.houseName);
    addHouse(rawProfileData?['house_name']);
    addHouse(rawProfileData?['houseName']);
    addHouse(rawProfileData?['family_house_name']);
    if (rawProfileData?['family_details'] is Map) {
      final fd = rawProfileData!['family_details'] as Map;
      addHouse(fd['house_name']);
      addHouse(fd['houseName']);
      addHouse(fd['family_house_name']);
    }

    final List<dynamic> subCandidates = [
      profile?.subName,
      profile?.subTharavadName,
      profile?.motherSubTharavad,
      profile?.lineageDetails.motherSubTharavad,
      rawProfileData?['sub_name'],
      rawProfileData?['subName'],
      rawProfileData?['sub_tharavad'],
      rawProfileData?['subTharavad'],
      rawProfileData?['sub_tharavadu'],
      rawProfileData?['subTharavadu'],
      rawProfileData?['tharavadu_sub_name'],
      rawProfileData?['tharavad_sub_name'],
      rawProfileData?['sub_taravad'],
      rawProfileData?['subTaravad'],
      rawProfileData?['sub_taravadu'],
      rawProfileData?['subTaravadu'],
      rawProfileData?['sub_clan'],
      rawProfileData?['subClan'],
      rawProfileData?['sub_clan_name'],
      rawProfileData?['branch_name'],
      rawProfileData?['branch'],
      rawProfileData?['mother_sub_taravad'],
      rawProfileData?['mother_sub_tharavad'],
      rawProfileData?['mother_sub_name'],
      rawProfileData?['father_sub_taravad'],
      rawProfileData?['father_sub_tharavad'],
      rawProfileData?['father_sub_name'],
      if (rawProfileData?['lineage_details'] case final Map m) ...[
        m['sub_name'],
        m['subName'],
        m['sub_tharavad'],
        m['subTharavad'],
        m['mother_sub_taravad'],
        m['mother_sub_tharavad'],
        m['mother_sub_name'],
      ],
      if (rawProfileData?['lineageDetails'] case final Map m) ...[
        m['sub_name'],
        m['subName'],
        m['sub_tharavad'],
        m['subTharavad'],
        m['mother_sub_taravad'],
        m['mother_sub_tharavad'],
        m['mother_sub_name'],
      ],
      rawProfileData?['shakha'],
      rawProfileData?['sakha'],
      rawProfileData?['sub_shakha'],
      rawProfileData?['subShakha'],
      rawProfileData?['sub_branch'],
      rawProfileData?['subBranch'],
    ];

    String? resolved;
    for (final s in subCandidates) {
      if (s == null) continue;
      final str = s.toString().trim();
      final lower = str.toLowerCase();
      if (str.isNotEmpty &&
          lower != 'null' &&
          lower != 'unknown' &&
          lower != 'none' &&
          lower != 'n/a' &&
          lower != 'nil' &&
          !houseNames.contains(lower)) {
        resolved = str;
        break;
      }
    }

    // Try extracting sub-branch if Tharavadu string contains parentheses e.g. "മുട്ടിൽ (കോട്ടയം)"
    if (resolved == null) {
      final rawTh = (rawProfileData?['taravad'] ??
              rawProfileData?['tharavadu'] ??
              rawProfileData?['mother_tharavadu'] ??
              profile?.tharavaduName ??
              profile?.motherTharavadu)
          ?.toString()
          .trim();
      if (rawTh != null && rawTh.isNotEmpty) {
        final parenMatch = RegExp(r'\(([^)]+)\)').firstMatch(rawTh);
        if (parenMatch != null) {
          final inside = parenMatch.group(1)?.trim();
          if (inside != null &&
              inside.isNotEmpty &&
              inside != 'പന്തി' &&
              inside != 'ബന്ധു' &&
              !houseNames.contains(inside.toLowerCase())) {
            resolved = inside;
          }
        }
      }
    }

    // If still not found, check if the clan itself has a known default sub-name in TharavaduService
    if (resolved == null) {
      final String? mTharavadu = profile?.motherTharavadu?.trim();
      final clanObj = (profile != null && profile.motherClanId > 0)
          ? TharavaduService.getClanById(profile.motherClanId)
          : ((mTharavadu != null && mTharavadu.isNotEmpty)
              ? TharavaduService.getClanByName(mTharavadu)
              : (rawProfileData?['taravad'] != null
                  ? TharavaduService.getClanByName(rawProfileData!['taravad'].toString())
                  : null));
      if (clanObj != null && clanObj.subName.trim().isNotEmpty) {
        final defSub = clanObj.subName.trim();
        if (!houseNames.contains(defSub.toLowerCase())) {
          resolved = defSub;
        }
      }
    }

    return resolved;
  }

  String? get _clanOrTharavadu {
    final profile = _profile;
    final rawProfileData = _rawProfileData;
    final subName = _subName;

    // Collect all known house name variants to strictly exclude them from clan text
    final Set<String> houseNames = {};
    void addHouse(dynamic val) {
      if (val != null) {
        final s = val.toString().trim().toLowerCase();
        if (s.isNotEmpty) {
          houseNames.add(s);
          houseNames.add(s.replaceAll(RegExp(r'\s+'), ''));
        }
      }
    }
    addHouse(profile?.houseName);
    addHouse(profile?.familyDetails.houseName);
    addHouse(rawProfileData?['house_name']);
    addHouse(rawProfileData?['houseName']);
    addHouse(rawProfileData?['family_house_name']);
    addHouse(rawProfileData?['familyHouseName']);
    addHouse(rawProfileData?['house']);
    if (rawProfileData?['family_details'] is Map) {
      final fd = rawProfileData!['family_details'] as Map;
      addHouse(fd['house_name']);
      addHouse(fd['houseName']);
      addHouse(fd['family_house_name']);
      addHouse(fd['familyHouseName']);
      addHouse(fd['house']);
    }
    if (rawProfileData?['familyDetails'] is Map) {
      final fd = rawProfileData!['familyDetails'] as Map;
      addHouse(fd['house_name']);
      addHouse(fd['houseName']);
      addHouse(fd['family_house_name']);
      addHouse(fd['familyHouseName']);
      addHouse(fd['house']);
    }

    final List<dynamic> clanCandidates = [
      profile?.tharavaduName.isNotEmpty == true ? profile?.tharavaduName : null,
      profile?.clan,
      profile?.motherTharavadu,
      profile?.fatherTharavadu,
      rawProfileData?['taravad'],
      rawProfileData?['taravadu'],
      rawProfileData?['tharavadu'],
      rawProfileData?['tharavad'],
      rawProfileData?['mother_tharavadu'],
      rawProfileData?['mother_taravad'],
      rawProfileData?['father_tharavadu'],
      rawProfileData?['father_taravad'],
      rawProfileData?['clan_name'],
      rawProfileData?['clanName'],
      rawProfileData?['clan'],
    ];

    String? clan;
    for (final c in clanCandidates) {
      if (c == null) continue;
      final str = c.toString().trim();
      final lower = str.toLowerCase();
      if (str.isNotEmpty &&
          lower != 'null' &&
          lower != 'unknown' &&
          lower != 'none' &&
          lower != 'n/a' &&
          !houseNames.contains(lower) &&
          !houseNames.contains(lower.replaceAll(RegExp(r'\s+'), ''))) {
        clan = str;
        break;
      }
    }

    if (clan != null) {
      for (final h in houseNames) {
        if (h.isNotEmpty) {
          clan = clan!
              .replaceAll(RegExp(RegExp.escape(h), caseSensitive: false), '')
              .replaceAll(RegExp(r'\(\s*\)'), '')
              .replaceAll(RegExp(r'\[\s*\]'), '')
              .replaceAll(RegExp(r'^\s*[\-\/]\s*'), '')
              .replaceAll(RegExp(r'\s*[\-\/]\s*$'), '')
              .replaceAll(RegExp(r'\s{2,}'), ' ')
              .trim();
        }
      }
      if (clan!.isEmpty) clan = null;
    }

    final int? clanId = (profile != null && profile.motherClanId > 0)
        ? profile.motherClanId
        : ((profile != null && profile.fatherClanId > 0)
            ? profile.fatherClanId
            : int.tryParse(rawProfileData?['clan_id']?.toString() ??
                rawProfileData?['clanId']?.toString() ??
                rawProfileData?['mother_clan_id']?.toString() ??
                ''));

    if (clan != null && clan.isNotEmpty) {
      return ClanDisplayWidget.resolveClanName(
        clanId: clanId != null && clanId > 0 ? clanId : null,
        rawName: clan,
        subName: subName,
      );
    } else if (subName != null && subName.isNotEmpty) {
      return subName;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: _loading
          ? const MatrimonyLoadingScreen(
              key: ValueKey('profile_loading_screen'),
              statusText: 'പ്രൊഫൈൽ വിവരങ്ങൾ ലഭ്യമാക്കുന്നു...',
              hasScaffold: true,
            )
          : _error != null && _profile == null
              ? Scaffold(
                  key: const ValueKey('profile_error_screen'),
                  appBar: AppBar(),
                  body: Center(child: Text(_error!)),
                )
              : _buildLoadedProfile(context, _profile!),
    );
  }

  Widget _buildLoadedProfile(BuildContext context, UserProfile profile) {
    return KeyedSubtree(
      key: ValueKey('profile_loaded_${profile.id}'),
      child: ListenableBuilder(
        listenable: MockData(),
        builder: (context, _) {
          final me = MockData().currentUser;

        // Direct Profile View / URL Guard:
        // If a user attempts to open an incompatible/restricted profile directly via ID or link,
        // completely block details, photos, and contact info, and show the clean polite message.
        if (me != null && !me.isAdmin && me.id != profile.id) {
          final isCompatible = MatchingService.isMatchEligible(me, profile);
          if (!isCompatible) {
            return Scaffold(
              backgroundColor: const Color(0xFFF9F7F3),
              appBar: AppBar(
                title: const Text('പ്രൊഫൈൽ ലഭ്യമല്ല'),
                backgroundColor: const Color(0xFF000080),
                foregroundColor: Colors.white,
              ),
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 32.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.shield_outlined,
                          size: 56,
                          color: Colors.amber.shade800,
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'ഈ പ്രൊഫൈൽ താങ്കളുടെ മാട്രിമോണിയൽ മാനദണ്ഡങ്ങളുമായി പൊരുത്തപ്പെടുന്നില്ല.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'ഗോത്ര ആചാരങ്ങളും പരസ്പര കുടുംബ നിയന്ത്രണങ്ങളും (Moiety & Kinship Rules) അനുസരിച്ച് ഈ പ്രൊഫൈലിലെ വിവരങ്ങൾ ലഭ്യമാക്കിയിട്ടില്ല.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF64748B),
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 32),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF000080),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('തിരികെ പോകുക'),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
        }

        final isGuest = me == null || me.role == 'guest';
        final bool isOwner = me != null && me.id == profile.id;
          final bool isViewerPremium = me != null &&
              VerifiedEntitlementRegistry.isActiveFor(me);
        final bool isClanAdUnlocked = _clanAdsWatched >= 3;
        final bool isLocked = !isViewerPremium && !isOwner;
        final bool isClanUnlocked = isOwner || isViewerPremium || isClanAdUnlocked;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(profile.name),
                ClanDisplayWidget(
                  clanId: (profile.motherClanId > 0
                          ? profile.motherClanId
                          : (profile.fatherClanId > 0 ? profile.fatherClanId : null)) ??
                      int.tryParse(_rawProfileData?['clan_id']?.toString() ??
                          _rawProfileData?['clanId']?.toString() ??
                          ''),
                  clanName: _clanOrTharavadu ?? (profile.motherTharavadu ?? profile.tharavaduName),
                  subName: _subName,
                  fallbackText: _clanOrTharavadu ?? '',
                  showMoietyBadge: false,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.normal,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          body: SingleChildScrollView(
            child: Column(
              children: [
                ProfileHeaderWidget(
                  profile: profile,
                  me: me,
                  isShortlisted: _isShortlisted,
                  onToggleShortlist: () =>
                      setState(() => _isShortlisted = !_isShortlisted),
                ),
                const SizedBox(height: 16),
                ClanVouchCardWidget(
                  profile: profile,
                  me: me,
                  onVouchSubmitted: () {
                    _loadProfile();
                  },
                ),
                const SizedBox(height: 16),
                ProfileFamilyWidget(
                  profile: profile,
                  isGuest: isGuest,
                  isUnlocked: isClanUnlocked,
                  adViewsCount: _clanAdsWatched,
                  subName: _subName,
                  rawProfileData: _rawProfileData,
                  onWatchAdToUnlock: _onWatchClanAd,
                  onUpgrade: _showUpgradeDialog,
                ),
                const SizedBox(height: 16),
                MarriageCompatibilityCardWidget(profile: profile, me: me),
                const SizedBox(height: 16),
                ProfileInfoGridWidget(
                  profile: profile,
                  isGuest: isGuest,
                  isLocked: isLocked,
                  isPhoneRevealed: _isPhoneRevealed,
                  isMutualAccepted: _isMutualMatch,
                  onUpgrade: _showUpgradeDialog,
                  onRevealPhone: () => setState(() => _isPhoneRevealed = true),
                ),
                const SizedBox(height: 16),
                if (GlobalFeaturesService.instance.compatibilityQuiz)
                  ProfilePreferencesWidget(profile: profile),
                const SizedBox(height: 16),
                ProfileActionsWidget(
                  profile: profile,
                  me: me,
                  isMutualMatch: _isMutualMatch,
                  actionFetchError: _actionFetchError,
                  actionRowsFetched: _actionRowsFetched,
                  profileMappingErrors: _profileMappingErrors,
                  onRetryFetch: _loadProfile,
                  onRequestHouseVisit: () {},
                  onCheckMutualMatchStatus: _checkMutualMatchStatus,
                  onContactViaAdmin: (context, profile) {},
                  onOneTimePhotoView: (context, photoUrl) {},
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        );
      },
    ),
    );
  }
}
