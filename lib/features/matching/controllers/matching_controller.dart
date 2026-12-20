import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../../../core/models/models.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/services/matching_service.dart';
import '../../../core/services/local_cache_service.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../../core/services/session_identity_guard.dart';
import '../../subscriptions/subscription_service.dart';
import '../../clan_feed/tharavadu_list.dart';

class MatchingController extends ChangeNotifier {
  bool _disposed = false;

  void _notifyListenersIfActive() {
    if (!_disposed) notifyListeners();
  }

  final Set<String> _shortlistedIds = {};
  final Set<String> _incomingInterestUserIds = {};
  final List<UserProfile> _skippedProfilesStack = [];
  final Map<String, DateTime> _skippedTimestamps = {};

  List<UserProfile> _allMatches = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _goldTrustOnly = false;
  bool _requestsOnly = false;
  String _searchQuery = '';
  String? _selectedClanFilter;
  DocumentSnapshot? _lastFirestoreDoc;
  bool _hasMore = true;
  bool _isLoadingMore = false;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _statusSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _feedSub;
  MatchingPoolCategory _poolCategory = MatchingPoolCategory.primaryStandard;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _firestoreMatchesSub;

  Set<String> get shortlistedIds => _shortlistedIds;
  Set<String> get incomingInterestUserIds => _incomingInterestUserIds;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  bool get goldTrustOnly => _goldTrustOnly;
  bool get requestsOnly => _requestsOnly;
  String get searchQuery => _searchQuery;
  String? get selectedClanFilter => _selectedClanFilter;
  bool get hasMore => _hasMore;
  bool get isLoadingMore => _isLoadingMore;
  MatchingPoolCategory get poolCategory => _poolCategory;

  void setRequestsOnly(bool val) {
    if (_requestsOnly != val) {
      _requestsOnly = val;
      _notifyListenersIfActive();
    }
  }

  void setPoolCategory(MatchingPoolCategory category) {
    if (_poolCategory != category) {
      _poolCategory = category;
      _allMatches.clear();
      _lastFirestoreDoc = null;
      _hasMore = true;
      _notifyListenersIfActive();
      refreshMatches();
    }
  }

  List<UserProfile> get matches {
    final me = MockData().currentUser;
    if (me == null || !me.hasMandatoryDetails || me.role == 'family_tree') {
      return [];
    }
    final deletedIds = LocalCacheService.instance.getDeletedProfileIds();
    var filtered = _allMatches.where((p) {
      if (!p.hasMandatoryDetails) {
        debugPrint('[Profile Filter EXCLUDED: Matches] Profile "${p.name}" (${p.id}) excluded because: Missing mandatory details');
        return false;
      }
      if (MockData().interactedProfileIds.contains(p.id)) {
        debugPrint('[Profile Filter EXCLUDED: Matches] Profile "${p.name}" (${p.id}) excluded because: Profile interacted/dismissed');
        return false;
      }
      if (deletedIds.contains(p.id) || p.accountStatus.name.toLowerCase() == 'deleted') {
        debugPrint('[Profile Filter EXCLUDED: Matches] Profile "${p.name}" (${p.id}) excluded because: Marked as deleted');
        return false;
      }
      return true;
    }).toList();

    if (_goldTrustOnly) {
      filtered = filtered.where((p) => p.isGoldTrust).toList();
    }

    if (_requestsOnly) {
      filtered = filtered
          .where((p) => _incomingInterestUserIds.contains(p.id))
          .toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      filtered = filtered.where((p) {
        return p.name.toLowerCase().contains(q) ||
            p.job.toLowerCase().contains(q) ||
            p.region.toLowerCase().contains(q) ||
            (p.motherTharavadu?.toLowerCase().contains(q) ?? false) ||
            (p.fatherTharavadu?.toLowerCase().contains(q) ?? false);
      }).toList();
    }

    if (_selectedClanFilter != null && _selectedClanFilter!.isNotEmpty) {
      filtered = filtered.where((p) {
        final fClan = getClanById(p.fatherClanId)?.name ?? p.fatherTharavadu ?? '';
        final mClan = getClanById(p.motherClanId)?.name ?? p.motherTharavadu ?? '';
        return fClan.contains(_selectedClanFilter!) || mClan.contains(_selectedClanFilter!);
      }).toList();
    }

    final candidatesMaps = filtered.map((e) => e.toMap()).toList();
    final filteredMaps = _filterStrictMatches(
      currentUser: me.toMap(),
      candidates: candidatesMaps,
      category: _poolCategory,
    );
    final filteredIds = filteredMaps.map((e) => e['id']?.toString()).toSet();
    filtered = filtered.where((e) => filteredIds.contains(e.id)).toList();

    return filtered;
  }

  Future<void> initialize() async {
    if (_disposed) return;
    TharavaduService.instance.fetchDisplayLabels();
    _allMatches.clear();
    _lastFirestoreDoc = null;
    _hasMore = true;
    _shortlistedIds.clear();
    _incomingInterestUserIds.clear();

    final me = MockData().currentUser;
    if (me != null) {
      if (MatchingService.isDualSameLineage(me)) {
        _poolCategory = MatchingPoolCategory.dualSameRecalculation;
      }
      _shortlistedIds.addAll(me.favoriteProfileIds);
    }

    // Await profile refresh first so we have the logged in user's profile and lineage data
    await refreshStatusAndProfile();
    if (_disposed) return;
    await refreshMatches();
    if (_disposed) return;
    _subscribeToRealtimeMatches();
  }

  void _subscribeToRealtimeMatches() {
    if (_disposed) return;
    try {
      if (Firebase.apps.isNotEmpty) {
        _firestoreMatchesSub?.cancel();
        _firestoreMatchesSub = FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .limit(100)
            .snapshots()
            .listen((snapshot) {
          if (_disposed) return;
          for (final change in snapshot.docChanges) {
            final docId = change.doc.id;
            final docData = change.doc.data();
            final cleanEmail = docData != null
                ? ProfileEmailLookupHelper.normalizeEmail(docData['email']?.toString())
                : '';

            final bool isExplicitlyDeleted = change.type == DocumentChangeType.removed ||
                (docData != null && (
                  ProfileEmailLookupHelper.isDeletedMap(docData) || 
                  docData['approval_status'] == 'deleted' || 
                  docData['status'] == 'deleted' ||
                  docData['approval_status'] == 'rejected' ||
                  docData['account_status'] == 'deleted'
                ));

            if (isExplicitlyDeleted) {
              _allMatches.removeWhere((p) => p.id == docId || (cleanEmail.isNotEmpty && p.email == cleanEmail));
              MockData().removeProfile(docId);
              LocalCacheService.instance.markProfileDeleted(docId);
              if (cleanEmail.isNotEmpty) {
                LocalCacheService.instance.markProfileDeleted(cleanEmail);
              }
            } else if (docData != null) {
              final candProfile = UserProfile.fromMap(docData);
              if (isApprovedStatus(docData) || isApprovedStatus(candProfile) || candProfile.hasMandatoryDetails) {
                final idx = _allMatches.indexWhere((p) => p.id == docId || (cleanEmail.isNotEmpty && p.email == cleanEmail));
                if (idx != -1) {
                  _allMatches[idx] = candProfile;
                } else {
                  _allMatches.add(candProfile);
                }
                MockData().syncProfileData(candProfile);
              }
            }
          }
          _notifyListenersIfActive();
        });
      }
    } catch (e) {
      debugPrint('Realtime matches listener notice: $e');
    }
  }

  void setGoldTrustOnly(bool value) {
    _goldTrustOnly = value;
    _notifyListenersIfActive();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _notifyListenersIfActive();
  }

  void setClanFilter(String? clan) {
    _selectedClanFilter = clan;
    _notifyListenersIfActive();
  }

  static bool isApprovedStatus(dynamic profileOrRow) {
    if (profileOrRow == null) return false;

    if (profileOrRow is UserProfile) {
      if (profileOrRow.isApproved || profileOrRow.hasMandatoryDetails) return true;
    } else if (profileOrRow is Map) {
      if (profileOrRow['is_approved'] == true || profileOrRow['is_approved']?.toString().toLowerCase() == 'true') return true;
    }

    String accStatus = '';
    String statusVal = '';
    String regStatus = '';
    String apprStatus = '';
    String roleVal = '';
    bool isVerified = false;

    if (profileOrRow is UserProfile) {
      accStatus = profileOrRow.accountStatus.name;
      statusVal = profileOrRow.verificationStatus;
      regStatus = profileOrRow.registrationStatus;
      roleVal = profileOrRow.role;
    } else if (profileOrRow is Map) {
      accStatus = (profileOrRow['account_status'] ?? '').toString();
      statusVal =
          (profileOrRow['status'] ?? profileOrRow['verification_status'] ?? '')
              .toString();
      regStatus = (profileOrRow['registration_status'] ?? '').toString();
      apprStatus = (profileOrRow['approval_status'] ?? '').toString();
      roleVal = (profileOrRow['role'] ?? '').toString();
      isVerified =
          profileOrRow['is_verified'] == true ||
          profileOrRow['is_verified']?.toString().toLowerCase() == 'true';
    }

    final accUpper = accStatus.trim().toUpperCase();
    final statusUpper = statusVal.trim().toUpperCase();
    final regUpper = regStatus.trim().toUpperCase();
    final apprUpper = apprStatus.trim().toUpperCase();
    final roleUpper = roleVal.trim().toUpperCase();

    return (accUpper.isEmpty || apprUpper.isEmpty || statusUpper.isEmpty ||
        accUpper == 'APPROVED' ||
        accUpper == 'ACTIVE' ||
        accUpper == 'LIVE' ||
        statusUpper == 'APPROVED' ||
        statusUpper == 'ACTIVE' ||
        statusUpper == 'LIVE' ||
        regUpper == 'APPROVED' ||
        regUpper == 'ACTIVE' ||
        regUpper == 'LIVE' ||
        apprUpper == 'APPROVED' ||
        apprUpper == 'ACTIVE' ||
        apprUpper == 'LIVE' ||
        roleUpper == 'USER' ||
        roleUpper == 'MEMBER' ||
        roleUpper == 'ADMIN' ||
        roleUpper == 'SUPER_ADMIN' ||
        isVerified);
  }

  Future<void> refreshStatusAndProfile([BuildContext? context]) async {
    if (_disposed) return;
    if (_isRefreshing) return;
    _isRefreshing = true;
    _notifyListenersIfActive();

    try {
      String? currentUserId;
      String? currentEmail;
      try {
        final authUser = FirebaseAuth.instance.currentUser;
        currentUserId = authUser?.uid;
        currentEmail = authUser?.email;
      } catch (_) {}

      currentUserId ??= MockData().currentUser?.id;
      currentEmail ??= MockData().currentUser?.email;

      Map<String, dynamic>? freshRow;
      if (currentUserId != null && currentUserId.isNotEmpty) {
        try {
          final doc = await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(currentUserId)
              .get();
          if (_disposed) return;
          if (doc.exists && doc.data() != null) {
            freshRow = Map<String, dynamic>.from(doc.data()!);
            freshRow['id'] = doc.id;
          }
        } catch (_) {}
      }

      if (freshRow == null && currentEmail != null && currentEmail.isNotEmpty) {
        try {
          final q = await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .where('email', isEqualTo: currentEmail)
              .limit(1)
              .get();
          if (_disposed) return;
          if (q.docs.isNotEmpty) {
            freshRow = Map<String, dynamic>.from(q.docs.first.data());
            freshRow['id'] = q.docs.first.id;
          }
        } catch (_) {}
      }

      if (freshRow == null && currentUserId != null && currentUserId.isNotEmpty) {
        try {
          final doc = await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUserId)
              .get(const GetOptions(source: Source.serverAndCache));
          if (_disposed) return;
          if (doc.exists && doc.data() != null) {
            freshRow = Map<String, dynamic>.from(doc.data()!);
            freshRow['id'] = doc.id;
          }
        } catch (_) {}
      }

      // Offline fallback: load from LocalCacheService
      if (freshRow == null && currentUserId != null && currentUserId.isNotEmpty) {
        freshRow = LocalCacheService.instance.getCachedUserProfile(currentUserId, allowExpiredFallback: true);
      }

      if (_disposed) return;

      if (freshRow != null) {
        if (currentUserId != null && currentUserId.isNotEmpty) {
          unawaited(LocalCacheService.instance.cacheUserProfile(currentUserId, freshRow));
        }
        final updatedProfile = UserProfile.fromMap(freshRow);
        MockData().updateCurrentUser(updatedProfile);
        final bool approved = isApprovedStatus(freshRow);

        if (context != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                approved
                    ? 'Verification Approved! Access granted to Matches.'
                    : 'Current Status: ${freshRow['account_status'] ?? freshRow['status'] ?? freshRow['approval_status'] ?? 'Pending'}',
              ),
              backgroundColor: approved ? Colors.green : Colors.orangeAccent,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (_) {
    } finally {
      _isRefreshing = false;
      _notifyListenersIfActive();
    }
  }

  Future<void> refreshMatches() async {
    if (_disposed) return;
    _isLoading = true;
    _notifyListenersIfActive();

    try {
      var me = MockData().currentUser;
      String? currentAuthUid;
      try {
        final authUser = FirebaseAuth.instance.currentUser;
        currentAuthUid = authUser?.uid;
        if (me != null &&
            authUser != null &&
            !SessionIdentityGuard.profileMatchesFirebaseUser(me, authUser)) {
          MockData().clearCurrentUserMemory();
          me = null;
        }
        if (me == null && authUser != null) {
          final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(authUser.email);
          final lookupIds = <String>{
            if (SessionIdentityGuard.isRealUserEmail(cleanEmail)) cleanEmail,
            authUser.uid,
          };

          for (final cacheKey in lookupIds) {
            final cachedMe = LocalCacheService.instance.getCachedUserProfile(
              cacheKey,
              allowExpiredFallback: true,
            );
            if (cachedMe != null &&
                SessionIdentityGuard.profileMapMatchesIdentity(
                  cachedMe,
                  uid: authUser.uid,
                  email: cleanEmail,
                )) {
              me = UserProfile.fromMap(cachedMe);
              MockData().updateCurrentUser(me);
              break;
            }
          }

          if (me == null) {
            for (final docId in lookupIds) {
              try {
                final doc = await FirebaseFirestore.instance
                    .collection('kurichiyar_profiles')
                    .doc(docId)
                    .get(const GetOptions(source: Source.serverAndCache));
                if (_disposed) return;
                if (doc.exists && doc.data() != null) {
                  final data = Map<String, dynamic>.from(doc.data()!);
                  data['id'] = data['id'] ?? doc.id;
                  if (SessionIdentityGuard.profileMapMatchesIdentity(
                    data,
                    uid: authUser.uid,
                    email: cleanEmail,
                  )) {
                    me = UserProfile.fromMap(data);
                    MockData().updateCurrentUser(me);
                    unawaited(LocalCacheService.instance.cacheUserProfile(docId, data));
                    break;
                  }
                }
              } catch (_) {}
            }
          }
          if (me == null) {
            try {
              final doc = await FirebaseFirestore.instance
                  .collection('users')
                  .doc(authUser.uid)
                  .get(const GetOptions(source: Source.serverAndCache));
              if (_disposed) return;
              if (doc.exists && doc.data() != null) {
                final data = Map<String, dynamic>.from(doc.data()!);
                data['id'] = data['id'] ?? doc.id;
                if (SessionIdentityGuard.profileMapMatchesIdentity(
                  data,
                  uid: authUser.uid,
                  email: cleanEmail,
                )) {
                  me = UserProfile.fromMap(data);
                  MockData().updateCurrentUser(me);
                  unawaited(LocalCacheService.instance.cacheUserProfile(authUser.uid, data));
                }
              }
            } catch (_) {}
          }
        }
      } catch (_) {}

      if (_disposed) return;
      if (me == null) {
        _allMatches = [];
        _isLoading = false;
        _notifyListenersIfActive();
        return;
      }

      final UserProfile currentMe = me;
      final List<UserProfile> finalFeed = [];

      // 1. Fetch from Firestore kurichiyar_profiles collection
      try {
        final kSnap = await FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .limit(50)
            .get(const GetOptions(source: Source.serverAndCache));
        if (_disposed) return;

        if (kSnap.docs.isNotEmpty) {
          _lastFirestoreDoc = kSnap.docs.last;
          _hasMore = kSnap.docs.length >= 50;
        } else {
          _hasMore = false;
        }

        for (final doc in kSnap.docs) {
          final pId = doc.id;
          if (pId == currentAuthUid || pId == currentMe.id) {
            continue;
          }

          final data = Map<String, dynamic>.from(doc.data());
          data['id'] = data['id'] ?? pId;
          unawaited(LocalCacheService.instance.cacheUserProfile(pId, data));
          final candProfile = UserProfile.fromMap(data);

          if (!isApprovedStatus(data) && !isApprovedStatus(candProfile)) {
            continue;
          }

          if (candProfile.gender == currentMe.gender) continue;
          if (!MatchingService.isMatchEligible(
            currentMe,
            candProfile,
            poolCategory: _poolCategory,
          )) {
            continue;
          }

          if (!finalFeed.any((p) => p.id == candProfile.id)) {
            finalFeed.add(candProfile);
          }
        }
      } catch (e) {
        if (_disposed) return;
        debugPrint('Firestore kurichiyar_profiles fetch error: $e');
      }

      // 2. Fetch from Firestore users collection
      try {
        final uSnap = await FirebaseFirestore.instance
            .collection('users')
            .limit(50)
            .get(const GetOptions(source: Source.serverAndCache));
        if (_disposed) return;

        for (final doc in uSnap.docs) {
          final pId = doc.id;
          if (pId == currentAuthUid || pId == currentMe.id) {
            continue;
          }

          final data = Map<String, dynamic>.from(doc.data());
          data['id'] = data['id'] ?? pId;
          unawaited(LocalCacheService.instance.cacheUserProfile(pId, data));
          final candProfile = UserProfile.fromMap(data);

          if (!isApprovedStatus(data) && !isApprovedStatus(candProfile)) {
            continue;
          }

          if (candProfile.gender == currentMe.gender) continue;
          if (!MatchingService.isMatchEligible(
            currentMe,
            candProfile,
            poolCategory: _poolCategory,
          )) {
            continue;
          }

          if (!finalFeed.any((p) => p.id == candProfile.id)) {
            finalFeed.add(candProfile);
          }
        }
      } catch (e) {
        if (_disposed) return;
        debugPrint('Firestore users fetch error: $e');
      }

      // 3. Always merge eligible approved profiles from MockData & LocalCacheService (deduplicated by ID & email)
      for (final candProfile in MockData().profiles) {
        if (candProfile.id == currentMe.id ||
            (currentMe.email.isNotEmpty &&
                candProfile.email.isNotEmpty &&
                currentMe.email.toLowerCase() == candProfile.email.toLowerCase())) {
          continue;
        }
        if (candProfile.gender == currentMe.gender) continue;
        if (!isApprovedStatus(candProfile)) continue;
        if (!MatchingService.isMatchEligible(
          currentMe,
          candProfile,
          poolCategory: _poolCategory,
        )) {
          continue;
        }
        if (!finalFeed.any((p) =>
            p.id == candProfile.id ||
            (p.email.isNotEmpty &&
                candProfile.email.isNotEmpty &&
                p.email.toLowerCase() == candProfile.email.toLowerCase()))) {
          finalFeed.add(candProfile);
        }
      }

      final cachedList = LocalCacheService.instance.getCachedProfilesList(allowExpiredFallback: true);
      for (final row in cachedList) {
        try {
          final candProfile = UserProfile.fromMap(row);
          if (candProfile.id == currentMe.id ||
              (currentMe.email.isNotEmpty &&
                  candProfile.email.isNotEmpty &&
                  currentMe.email.toLowerCase() == candProfile.email.toLowerCase())) {
            continue;
          }
          if (candProfile.gender == currentMe.gender) continue;
          if (!isApprovedStatus(row) && !isApprovedStatus(candProfile)) continue;
          if (!MatchingService.isMatchEligible(
            currentMe,
            candProfile,
            poolCategory: _poolCategory,
          )) {
            continue;
          }
          if (!finalFeed.any((p) =>
              p.id == candProfile.id ||
              (p.email.isNotEmpty &&
                  candProfile.email.isNotEmpty &&
                  p.email.toLowerCase() == candProfile.email.toLowerCase()))) {
            finalFeed.add(candProfile);
          }
        } catch (_) {}
      }

      finalFeed.sort((a, b) {
        final scoreA = MatchingService.calculateMatchScore(currentMe, a);
        final scoreB = MatchingService.calculateMatchScore(currentMe, b);
        return scoreB.compareTo(scoreA);
      });

      try {
        final shortlistSnap = await FirebaseFirestore.instance
            .collection('user_shortlists')
            .where('user_id', isEqualTo: currentMe.id)
            .get();
        if (_disposed) return;

        final incomingSnap = await FirebaseFirestore.instance
            .collection('profile_interests')
            .where('receiver_id', isEqualTo: currentMe.id)
            .where('status', isEqualTo: 'pending')
            .get();
        if (_disposed) return;

        _shortlistedIds.clear();
        for (final doc in shortlistSnap.docs) {
          final sId = doc.data()['shortlisted_profile_id'] ?? doc.data()['shortlisted_user_id'];
          if (sId != null) _shortlistedIds.add(sId.toString());
        }

        _incomingInterestUserIds.clear();
        for (final doc in incomingSnap.docs) {
          final sId = doc.data()['sender_id'];
          if (sId != null) _incomingInterestUserIds.add(sId.toString());
        }

        // Query Supabase REST API `user_express_interests` for pending incoming requests
        if (!kIsWeb) {
          try {
            final supabaseUrl = (dotenv.env['SUPABASE_URL'] ??
                    'https://noidreeslytswkmsnmcn.supabase.co')
                .replaceAll(RegExp(r'/+$'), '');
            final anonKey = (dotenv.env['SUPABASE_ANON_KEY'] ?? '').trim();
            if (anonKey.isNotEmpty) {
              final sbUrl = Uri.parse(
                '$supabaseUrl/rest/v1/user_express_interests?receiver_id=eq.${currentMe.id}&status=eq.pending&select=sender_id',
              );
              final sbRes = await http.get(
                sbUrl,
                headers: {
                  'apikey': anonKey,
                  'Authorization': 'Bearer $anonKey',
                },
              ).timeout(const Duration(seconds: 2));
              if (_disposed) return;

              if (sbRes.statusCode == 200) {
                final list = jsonDecode(sbRes.body);
                if (list is List) {
                  for (final item in list) {
                    final sId = item['sender_id'];
                    if (sId != null) _incomingInterestUserIds.add(sId.toString());
                  }
                }
              }
            }
          } catch (_) {
            if (_disposed) return;
          }
        }
      } catch (_) {
        if (_disposed) return;
      }

      if (_disposed) return;
      _allMatches = SubscriptionService.instance.sortByPriority(finalFeed);
      if (_allMatches.isNotEmpty) {
        unawaited(LocalCacheService.instance.cacheMatchesList(_allMatches.map((p) => p.toMap()).toList()));
      }
    } catch (e) {
      if (_disposed) return;
      debugPrint('Error loading matches dynamically: $e');
      if (_allMatches.isEmpty) {
        final cachedMatches = LocalCacheService.instance.getCachedMatchesList(allowExpiredFallback: true);
        if (cachedMatches.isNotEmpty) {
          _allMatches = cachedMatches.map((m) => UserProfile.fromMap(m)).toList();
        } else {
          final cachedList = LocalCacheService.instance.getCachedProfilesList(allowExpiredFallback: true);
          if (cachedList.isNotEmpty) {
            _allMatches = cachedList.map((m) => UserProfile.fromMap(m)).toList();
          }
        }
      }
    } finally {
      _isLoading = false;
      _notifyListenersIfActive();
    }
  }

  /// Paginated fetch for additional matches
  Future<void> loadMoreMatches() async {
    if (_disposed) return;
    if (_isLoadingMore || !_hasMore) return;
    final me = MockData().currentUser;
    if (me == null || _lastFirestoreDoc == null) {
      _hasMore = false;
      return;
    }

    _isLoadingMore = true;
    _notifyListenersIfActive();

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .startAfterDocument(_lastFirestoreDoc!)
          .limit(20)
          .get(const GetOptions(source: Source.serverAndCache));
      if (_disposed) return;

      if (snapshot.docs.isEmpty) {
        _hasMore = false;
      } else {
        _lastFirestoreDoc = snapshot.docs.last;
        _hasMore = snapshot.docs.length >= 20;

        final List<UserProfile> moreFeed = [];
        String? currentAuthUid;
        try {
          currentAuthUid = FirebaseAuth.instance.currentUser?.uid;
        } catch (_) {}

        for (final doc in snapshot.docs) {
          final pId = doc.id;
          if (pId == currentAuthUid || pId == me.id) continue;
          final data = Map<String, dynamic>.from(doc.data());
          data['id'] = data['id'] ?? pId;
          unawaited(LocalCacheService.instance.cacheUserProfile(pId, data));
          final candProfile = UserProfile.fromMap(data);
          if (!isApprovedStatus(data) && !isApprovedStatus(candProfile)) continue;
          if (candProfile.gender == me.gender) continue;
          if (!MatchingService.isMatchEligible(
            me,
            candProfile,
            poolCategory: _poolCategory,
          )) {
            continue;
          }
          moreFeed.add(candProfile);
        }
        final existingIds = _allMatches.map((p) => p.id).toSet();
        _allMatches.addAll(moreFeed.where((p) => !existingIds.contains(p.id)));
      }
    } catch (e) {
      if (_disposed) return;
      debugPrint('Load more matches error: $e');
    } finally {
      _isLoadingMore = false;
      _notifyListenersIfActive();
    }
  }

  void handleSkip(BuildContext context, UserProfile target) {
    HapticFeedback.selectionClick();
    _skippedTimestamps[target.id] = DateTime.now();
    _skippedProfilesStack.add(target);
    MockData().interactedProfileIds.add(target.id);
    _notifyListenersIfActive();

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('അടുത്ത പ്രൊഫൈലിലേക്ക് മാറ്റി: ${target.name}'),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: '↩️ അൺഡൂ (Undo)',
          textColor: Colors.amberAccent,
          onPressed: () => undoLastSkip(context),
        ),
      ),
    );
  }

  void undoLastSkip(BuildContext context) {
    if (_skippedProfilesStack.isEmpty) return;
    final lastSkipped = _skippedProfilesStack.removeLast();
    final skippedAt = _skippedTimestamps[lastSkipped.id];

    if (skippedAt != null &&
        DateTime.now().difference(skippedAt) <= const Duration(minutes: 10)) {
      HapticFeedback.mediumImpact();
      MockData().interactedProfileIds.remove(lastSkipped.id);
      _notifyListenersIfActive();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${lastSkipped.name}-ന്റെ പ്രൊഫൈൽ പുനഃസ്ഥാപിച്ചു (Restored)',
          ),
          backgroundColor: Colors.blue.shade700,
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('10 മിനിറ്റ് സമയം കഴിഞ്ഞതിനാൽ അൺഡൂ ചെയ്യാനാകില്ല.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> toggleShortlist(BuildContext context, UserProfile profile) async {
    if (_disposed) return;
    final me = MockData().currentUser;
    if (me == null) return;
    final isCurrentlyShortlisted = _shortlistedIds.contains(profile.id);

    if (isCurrentlyShortlisted) {
      _shortlistedIds.remove(profile.id);
    } else {
      _shortlistedIds.add(profile.id);
    }
    _notifyListenersIfActive();

    try {
      if (isCurrentlyShortlisted) {
        final q = await FirebaseFirestore.instance
            .collection('user_shortlists')
            .where('user_id', isEqualTo: me.id)
            .where('shortlisted_profile_id', isEqualTo: profile.id)
            .get();
        if (_disposed) return;
        for (final doc in q.docs) {
          await doc.reference.delete();
          if (_disposed) return;
        }

        if (context.mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Shortlist-ൽ നിന്ന് നീക്കി'),
              duration: Duration(seconds: 1),
            ),
          );
        }
      } else {
        await FirebaseFirestore.instance.collection('user_shortlists').add({
          'user_id': me.id,
          'shortlisted_profile_id': profile.id,
          'created_at': FieldValue.serverTimestamp(),
        });
        if (_disposed) return;

        if (context.mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ഷോർട്ട്ലിസ്റ്റിൽ ചേർത്തു ⭐'),
              duration: Duration(seconds: 1),
            ),
          );
        }
      }
    } catch (e) {
      if (_disposed) return;
      if (isCurrentlyShortlisted) {
        _shortlistedIds.add(profile.id);
      } else {
        _shortlistedIds.remove(profile.id);
      }
      _notifyListenersIfActive();
    }
  }

  List<Map<String, dynamic>> _filterStrictMatches({
    required Map<String, dynamic> currentUser,
    required List<Map<String, dynamic>> candidates,
    MatchingPoolCategory? category,
  }) {
    final me = UserProfile.fromMap(currentUser);
    final targetCategory = category ?? _poolCategory;

    final filtered = candidates.where((candidate) {
      try {
        final profile = UserProfile.fromMap(candidate);
        return MatchingService.isMatchEligible(
          me,
          profile,
          poolCategory: targetCategory,
        );
      } catch (e) {
        return false;
      }
    }).toList();

    filtered.sort((a, b) {
      try {
        final profileA = UserProfile.fromMap(a);
        final profileB = UserProfile.fromMap(b);

        if (profileA.isBoosted && !profileB.isBoosted) return -1;
        if (!profileA.isBoosted && profileB.isBoosted) return 1;

        final scoreA = MatchingService.calculateMatchScore(me, profileA);
        final scoreB = MatchingService.calculateMatchScore(me, profileB);
        return scoreB.compareTo(scoreA);
      } catch (_) {
        return 0;
      }
    });

    return filtered;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_firestoreMatchesSub?.cancel());
    unawaited(_statusSub?.cancel());
    unawaited(_feedSub?.cancel());
    super.dispose();
  }
}
