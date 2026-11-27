import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../registration/public_hub_cashfree_paywall_sheet.dart';
import '../../core/services/registration_route_helper.dart';
import '../family_tree/family_registration_screen.dart';
import '../../core/services/first_use_helper_service.dart';
import '../../core/widgets/one_time_malayalam_helper_card.dart';

import '../moiety_checker/checker_screen.dart';
import '../../core/models/models.dart';
import '../../core/widgets/universal_profile_card.dart';
import '../../core/widgets/notification_bell_icon.dart';
import '../settings/guest_settings_screen.dart';
import '../../core/services/biometric_auth_service.dart';
import '../../core/services/personalized_feed_service.dart';
import '../../core/services/local_cache_service.dart';
import '../../core/widgets/sponsored_banner_card.dart';
import '../clan_feed/widgets/tharavadu_story_tray.dart';
import '../../core/widgets/watermarked_image.dart';
import '../../core/widgets/fullscreen_image_viewer.dart';
import '../../core/utils/mock_data.dart';
import '../../core/utils/photo_helper.dart';
import '../tharavadu_status/ui/screens/guest_status_page.dart';

class PublicHubScreen extends StatefulWidget {
  const PublicHubScreen({super.key});

  @override
  State<PublicHubScreen> createState() => _PublicHubScreenState();
}

class _PublicHubScreenState extends State<PublicHubScreen> {
  int _currentIndex = 0;
  final List<Map<String, dynamic>> _profiles = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  DocumentSnapshot? _lastFirestoreDoc;
  static const int _pageSize = 10;
  final ScrollController _scrollController = ScrollController();
  Stream<QuerySnapshot>? _publicFeedPostsStream;

  @override
  void initState() {
    super.initState();
    try {
      if (Firebase.apps.isNotEmpty) {
        _publicFeedPostsStream = FirebaseFirestore.instance
            .collection('tharavadu_posts')
            .limit(15)
            .snapshots();
      }
    } catch (_) {}
    _scrollController.addListener(_onScroll);
    _fetchProfilesPage(refresh: true);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 250) {
      if (!_isLoadingMore && _hasMore) {
        _fetchProfilesPage(refresh: false);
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
    if (context.mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const GuestSettingsScreen(),
        ),
      );
    }
  }

  bool _isApprovedProfile(Map<String, dynamic> p) {
    final String role = (p['role'] ?? '').toString().toLowerCase();
    if (role == 'admin' || role == 'super_admin' || p['is_admin'] == true) {
      return false;
    }
    final bool isApproved = p['is_approved'] == true ||
        p['is_approved']?.toString().toLowerCase() == 'true' ||
        p['isApproved'] == true ||
        p['isApproved']?.toString().toLowerCase() == 'true' ||
        (p['registration_status'] ?? '').toString().toLowerCase() == 'approved' ||
        (p['registration_status'] ?? '').toString().toLowerCase() == 'active' ||
        (p['registration_status'] ?? '').toString().toLowerCase() == 'live' ||
        (p['account_status'] ?? '').toString().toLowerCase() == 'approved' ||
        (p['account_status'] ?? '').toString().toLowerCase() == 'active' ||
        (p['account_status'] ?? '').toString().toLowerCase() == 'live' ||
        (p['verification_status'] ?? '').toString().toLowerCase() == 'approved' ||
        (p['verification_status'] ?? '').toString().toLowerCase() == 'verified' ||
        (p['approval_status'] ?? '').toString().toLowerCase() == 'approved' ||
        (p['approval_status'] ?? '').toString().toLowerCase() == 'verified' ||
        (p['status'] ?? '').toString().toLowerCase() == 'approved' ||
        (p['status'] ?? '').toString().toLowerCase() == 'active' ||
        (p['status'] ?? '').toString().toLowerCase() == 'live';
    final bool isDeleted =
        p['is_deleted'] == true ||
        p['is_deleted']?.toString().toLowerCase() == 'true' ||
        (p['status'] ?? '').toString().toUpperCase() == 'DELETED' ||
        (p['account_status'] ?? '').toString().toUpperCase() == 'DELETED' ||
        LocalCacheService.instance.isProfileDeleted(p['id']?.toString() ?? '');
    final bool isBlocked =
        p['is_blocked'] == true || p['is_blocked']?.toString().toLowerCase() == 'true';
    final bool isBanned =
        p['is_banned'] == true || p['is_banned']?.toString().toLowerCase() == 'true';
    final bool isHidden = p['is_profile_hidden'] == true || p['is_hidden'] == true;
    if (!isApproved || isDeleted || isBlocked || isBanned || isHidden) return false;

    // Mandatory Profile Check (Tharavadu, Name, Age)
    final String pName = (p['name'] ?? p['full_name'] ?? p['fullName'] ?? '').toString().trim();
    if (pName.isEmpty || pName == 'Unknown' || pName == 'Unknown User' || pName == '—' || pName == '-') {
      return false;
    }
    final int pAge = p['age'] is int ? p['age'] as int : int.tryParse(p['age']?.toString() ?? '') ?? 0;
    if (pAge < 18) return false;

    final String mTharavadu = (p['mother_tharavadu'] ?? p['motherTharavadu'] ?? p['mothers_tarawad'] ?? p['mother_clan'] ?? p['taravad'] ?? p['tharavadu'] ?? '').toString().trim();
    final int mClanId = p['mother_clan_id'] is int ? p['mother_clan_id'] as int : int.tryParse(p['mother_clan_id']?.toString() ?? '') ?? 0;
    final String fTharavadu = (p['father_tharavadu'] ?? p['fatherTharavadu'] ?? p['father_clan'] ?? p['father_tharavad'] ?? '').toString().trim();
    final int fClanId = p['father_clan_id'] is int ? p['father_clan_id'] as int : int.tryParse(p['father_clan_id']?.toString() ?? '') ?? 0;
    final bool hasM = (mTharavadu.isNotEmpty && mTharavadu != '—' && mTharavadu != '-') || mClanId > 0;
    final bool hasF = (fTharavadu.isNotEmpty && fTharavadu != '—' && fTharavadu != '-') || fClanId > 0;
    return hasM && hasF;
  }

  Future<void> _fetchProfilesPage({bool refresh = false}) async {
    if (_isLoadingMore) return;
    if (!refresh && !_hasMore) return;

    if (refresh) {
      WatermarkedImage.clearWebImageCache();
      setState(() {
        _isLoading = true;
        _hasMore = true;
        _lastFirestoreDoc = null;
      });
    } else {
      setState(() {
        _isLoadingMore = true;
      });
    }

    try {
      List<Map<String, dynamic>> newItems = [];
      final getOptions = refresh
          ? const GetOptions(source: Source.server)
          : const GetOptions(source: Source.serverAndCache);

      // 1. Primary query from kurichiyar_profiles collection (matching main app schema)
      try {
        Query kpQuery = FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .limit(_pageSize);

        if (_lastFirestoreDoc != null) {
          kpQuery = kpQuery.startAfterDocument(_lastFirestoreDoc!);
        }

        QuerySnapshot snap;
        try {
          snap = await kpQuery.get(getOptions);
        } catch (_) {
          // Graceful fallback to cache if server is unreachable
          snap = await kpQuery.get(const GetOptions(source: Source.cache));
        }

        if (snap.docs.isNotEmpty) {
          _lastFirestoreDoc = snap.docs.last;
          for (final doc in snap.docs) {
            try {
              final data = Map<String, dynamic>.from(doc.data() as Map);
              data['id'] = data['id'] ?? doc.id;
              final resolvedPhoto = getSafePhotoUrl(data);
              if (resolvedPhoto.isNotEmpty) {
                data['photo_url'] = resolvedPhoto;
                data['photoUrl'] = resolvedPhoto;
                data['imageUrl'] = resolvedPhoto;
                data['image_url'] = resolvedPhoto;
              }
              if (_isApprovedProfile(data)) {
                newItems.add(data);
              }
            } catch (_) {}
          }
        }
      } catch (se) {
        debugPrint('kurichiyar_profiles page notice: $se');
      }

      // 2. Fallback to profiles collection if kurichiyar_profiles returned empty
      if (newItems.isEmpty) {
        try {
          Query firestoreQuery = FirebaseFirestore.instance
              .collection('profiles')
              .limit(_pageSize);

          if (_lastFirestoreDoc != null) {
            firestoreQuery = firestoreQuery.startAfterDocument(_lastFirestoreDoc!);
          }

          QuerySnapshot snap;
          try {
            snap = await firestoreQuery.get(getOptions);
          } catch (_) {
            snap = await firestoreQuery.get(const GetOptions(source: Source.cache));
          }

          if (snap.docs.isNotEmpty) {
            _lastFirestoreDoc = snap.docs.last;
            for (final doc in snap.docs) {
              try {
                final data = Map<String, dynamic>.from(doc.data() as Map);
                data['id'] = data['id'] ?? doc.id;
                final resolvedPhoto = getSafePhotoUrl(data);
                if (resolvedPhoto.isNotEmpty) {
                  data['photo_url'] = resolvedPhoto;
                  data['photoUrl'] = resolvedPhoto;
                  data['imageUrl'] = resolvedPhoto;
                  data['image_url'] = resolvedPhoto;
                }
                if (_isApprovedProfile(data)) {
                  newItems.add(data);
                }
              } catch (_) {}
            }
          }
        } catch (fe) {
          debugPrint('Firestore profiles page notice: $fe');
        }
      }

      // 3. Fallback to users collection if still empty
      if (newItems.isEmpty) {
        try {
          Query uQuery = FirebaseFirestore.instance
              .collection('users')
              .limit(_pageSize);

          if (_lastFirestoreDoc != null) {
            uQuery = uQuery.startAfterDocument(_lastFirestoreDoc!);
          }

          QuerySnapshot snap;
          try {
            snap = await uQuery.get(getOptions);
          } catch (_) {
            snap = await uQuery.get(const GetOptions(source: Source.cache));
          }

          if (snap.docs.isNotEmpty) {
            _lastFirestoreDoc = snap.docs.last;
            for (final doc in snap.docs) {
              try {
                final data = Map<String, dynamic>.from(doc.data() as Map);
                data['id'] = data['id'] ?? doc.id;
                final resolvedPhoto = getSafePhotoUrl(data);
                if (resolvedPhoto.isNotEmpty) {
                  data['photo_url'] = resolvedPhoto;
                  data['photoUrl'] = resolvedPhoto;
                  data['imageUrl'] = resolvedPhoto;
                  data['image_url'] = resolvedPhoto;
                }
                if (_isApprovedProfile(data)) {
                  newItems.add(data);
                }
              } catch (_) {}
            }
          }
        } catch (ue) {
          debugPrint('Firestore users page notice: $ue');
        }
      }

      // Strictly rely on Firestore profiles; no mock fallbacks
      _hasMore = newItems.length >= _pageSize;

      final personalizedList =
          PersonalizedFeedService.instance.sortFeed(newItems);

      if (mounted) {
        setState(() {
          if (refresh) {
            _profiles.clear();
            _profiles.addAll(personalizedList);
          } else {
            final existingIds = _profiles.map((p) => p['id']?.toString()).toSet();
            _profiles.addAll(
              personalizedList.where((p) => !existingIds.contains(p['id']?.toString())),
            );
          }
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching profiles page: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  Widget _buildPublicFeedPostsStream() {
    return StreamBuilder<QuerySnapshot>(
      stream: _publicFeedPostsStream,
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final List<Map<String, dynamic>> postItems = [];
        final now = DateTime.now();

        for (final d in docs) {
          final row = d.data() as Map<String, dynamic>;
          final expStr = row['expires_at']?.toString();
          if (expStr != null && expStr.isNotEmpty) {
            final expDt = DateTime.tryParse(expStr);
            if (expDt != null && now.isAfter(expDt)) continue;
          }
          final vis = (row['visibility'] ?? row['privacy_level'] ?? 'PUBLIC').toString().toUpperCase();
          if (vis.contains('THARAVAD_ONLY') || vis.contains('PRIVATE')) continue;

          final photoStr = getSafePhotoUrl(row);
          final postBytes = getSafePhotoBytes(row);
          final mediaUrl = photoStr.isNotEmpty ? photoStr : null;
          final text = (row['text'] ?? row['content'] ?? row['caption'] ?? '').toString();
          final senderName = (row['sender_name'] ?? row['author_name'] ?? row['creator_name'] ?? 'കുടുംബാംഗം').toString();
          final senderTharavadu = (row['sender_tharavadu'] ?? row['tharavadu_name'] ?? row['clan_name'] ?? 'കുറിച്ച്യർ തറവാട്').toString();
          final likesList = (row['likes'] is List) ? List<String>.from(row['likes']) : <String>[];
          final likesCount = (row['likes_count'] as num?)?.toInt() ?? likesList.length;

          postItems.add({
            'id': d.id,
            'text': text,
            'mediaUrl': mediaUrl,
            'photoUrl': mediaUrl,
            'imageUrl': mediaUrl,
            'imageBytes': postBytes,
            'senderName': senderName,
            'senderTharavadu': senderTharavadu,
            'likesCount': likesCount,
          });
        }

        // Rely strictly on dynamic Firestore posts; do not show dummy posts
        if (postItems.isEmpty) {
          return const SizedBox.shrink();
        }

        return Container(
          padding: const EdgeInsets.all(12.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.amber.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Row(
                      children: [
                        Icon(Icons.photo_library, size: 18, color: Color(0xFF000080)),
                        SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'അംഗങ്ങൾ പങ്കുവെച്ച ചിത്രങ്ങൾ & പോസ്റ്റുകൾ',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF000080),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Latest Member Posts & Photos (Public View)',
                                style: TextStyle(fontSize: 10, color: Colors.grey),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const GuestStatusPage(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.arrow_forward_ios, size: 11, color: Color(0xFF000080)),
                    label: const Text(
                      'എല്ലാം (View All)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF000080),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 195,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: postItems.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, i) {
                    final item = postItems[i];
                    final mediaUrl = getSafePhotoUrl(item);
                    final postBytes = getSafePhotoBytes(item);
                    final text = item['text'] as String? ?? '';
                    final senderName = item['senderName'] as String? ?? '';
                    final senderTharavadu = item['senderTharavadu'] as String? ?? '';
                    final likes = item['likesCount'] as int? ?? 0;
                    final hasMedia = mediaUrl.isNotEmpty || (postBytes != null && postBytes.isNotEmpty);

                    return InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const GuestStatusPage(),
                          ),
                        );
                      },
                      child: Container(
                        width: 170,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBF9F5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                          Expanded(
                            child: hasMedia
                                ? GestureDetector(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => FullscreenImageViewer(
                                            imageUrls: mediaUrl != null && mediaUrl.isNotEmpty ? [mediaUrl] : const [],
                                            imageBytes: postBytes,
                                          ),
                                        ),
                                      );
                                    },
                                    child: WatermarkedImage(
                                      imageUrl: mediaUrl ?? '',
                                      imageBytes: postBytes,
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      placeholderIcon: Icons.photo_library_outlined,
                                    ),
                                  )
                                : Container(
                                    color: const Color(0xFF000080).withValues(alpha: 0.08),
                                    padding: const EdgeInsets.all(8),
                                    alignment: Alignment.center,
                                    child: Text(
                                      text,
                                      maxLines: 4,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF000080),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        senderName,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF000080),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        const Icon(Icons.favorite, size: 11, color: Colors.red),
                                        const SizedBox(width: 2),
                                        Text(
                                          '$likes',
                                          style: const TextStyle(fontSize: 10, color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  senderTharavadu,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: Colors.amber.shade900,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A), // Navy Blue Header
        elevation: 0,
        leading: const Icon(Icons.menu, color: Colors.white),
        title: const Text(
          "Kurichiyar Matrimony",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          CircleAvatar(
            radius: 16,
            backgroundColor: Colors.amber.shade700,
            child: const Icon(Icons.person, size: 20, color: Colors.white),
          ),
          const SizedBox(width: 4),
          const NotificationBellIcon(),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: Colors.white),
            tooltip: 'ക്രമീകരണങ്ങൾ (Settings)',
            onPressed: () => _openSettings(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          WatermarkedImage.clearWebImageCache();
          await _fetchProfilesPage(refresh: true);
        },
        child: SingleChildScrollView(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const OneTimeMalayalamHelperCard(
              featureKey: FirstUseHelperService.publicHubIntro,
              title: 'കമ്മ്യൂണിറ്റി പബ്ലിക് ഹബ്ബ് (Public Hub Guide)',
              description: 'കുറിച്ച്യർ കമ്മ്യൂണിറ്റി പബ്ലിക് ഹബ്ബിലേക്ക് സ്വാഗതം!',
              bulletPoints: [
                'വിവാഹ ആലോചനകൾ: സമുദായ അംഗങ്ങളുടെ പ്രൊഫൈലുകൾ ബ്രൗസ് ചെയ്യാം.',
                'ഫോട്ടോകളും പോസ്റ്റുകളും: തറവാടുകളിലെ പുതിയ വിശേഷങ്ങളും അറിയിപ്പുകളും കാണാം.',
                'സൗജന്യ രജിസ്ട്രേഷൻ: നിങ്ങളുടെ പ്രൊഫൈൽ ചേർക്കാൻ സൗജന്യമായി രജിസ്റ്റർ ചെയ്യാം.',
              ],
              icon: Icons.hub_outlined,
              accentColor: Color(0xFF000080),
              margin: EdgeInsets.only(bottom: 12),
            ),
            // Search Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const TextField(
                decoration: InputDecoration(
                  icon: Icon(Icons.search, color: Colors.grey),
                  hintText: "പേരോ തറവാടോ തിരയുക...",
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 14),

            // ── Dynamic WhatsApp / Instagram-style Tharavadu Stories Tray ──
            const TharavaduStoryTray(isGuest: true),
            const SizedBox(height: 14),

            // ── Dynamic Member Feed Posts & Photos Stream (അംഗങ്ങൾ പങ്കുവെച്ച ചിത്രങ്ങൾ) ──
            _buildPublicFeedPostsStream(),
            const SizedBox(height: 14),

            // Top Feature Card (Register)
            InkWell(
              onTap: () async {
                final status = await RegistrationRouteHelper.getUserVerificationStatus();
                if (!context.mounted) return;
                if (status == 'pending' || status == 'rejected') {
                  Navigator.pushNamed(context, '/verification_pending');
                } else if (status == 'approved') {
                  Navigator.pushNamed(context, '/home');
                } else {
                  PublicHubCashfreePaywallSheet.show(context);
                }
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 105,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF800000), Color(0xFF2C1810)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.75),
                        Colors.black.withValues(alpha: 0.15),
                      ],
                    ),
                  ),
                  alignment: Alignment.bottomCenter,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "കുറിച്ച്യർ മാട്രിമോണി",
                            style: TextStyle(
                              color: Colors.amber,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            "അംഗമാകാൻ ഇപ്പോൾ രജിസ്റ്റർ ചെയ്യൂ",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF22C55E),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF22C55E).withValues(alpha: 0.4),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.person_add, color: Colors.white, size: 16),
                            SizedBox(width: 6),
                            Text(
                              "രജിസ്റ്റർ ചെയ്യുക",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 3 Small Desks (Moiety, Matches, Events)
            Row(
              children: [
                _buildSmallDesk(
                  title: "Moiety\nChecker",
                  color: const Color(0xFFFFE4E6),
                  icon: Icons.favorite,
                  iconColor: Colors.pink,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            const MoietyCheckerScreen(isGuest: true),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 10),
                _buildSmallDesk(
                  title: "Matches\nDesk",
                  color: const Color(0xFFE0F2FE),
                  icon: Icons.groups,
                  iconColor: Colors.blue,
                  onTap: () => PublicHubCashfreePaywallSheet.show(context),
                ),
                const SizedBox(width: 10),
                _buildSmallDesk(
                  title: "Events\nGuide",
                  color: const Color(0xFFFEF3C7),
                  icon: Icons.calendar_month,
                  iconColor: Colors.amber.shade800,
                  onTap: () => PublicHubCashfreePaywallSheet.show(context),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Register / Login Bar
            InkWell(
              onTap: () async {
                final status = await RegistrationRouteHelper.getUserVerificationStatus();
                if (!context.mounted) return;
                if (status == 'pending' || status == 'rejected') {
                  Navigator.pushNamed(context, '/verification_pending');
                } else if (status == 'approved') {
                  Navigator.pushNamed(context, '/home');
                } else {
                  PublicHubCashfreePaywallSheet.show(context);
                }
              },
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E3A8A),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "രജിസ്റ്റർ ചെയ്യുക / Login",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios,
                      color: Colors.white70,
                      size: 14,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Dynamically show verified profile if available from Firestore
            if (_profiles.isNotEmpty) ...[
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "സ്ഥിരീകരിച്ച പൊരുത്തങ്ങൾ",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
                ],
              ),
              const SizedBox(height: 12),
              Builder(
                builder: (context) {
                  final first = _profiles.first;
                  final pName = (first['full_name'] ?? first['name'] ?? 'അംഗം').toString();
                  final pAge = first['age']?.toString() ?? '';
                  final pDistrict = (first['district'] ?? first['native_place'] ?? '').toString();
                  final pClan = (first['mother_tharavadu'] ?? first['tharavadu_name'] ?? '').toString();
                  final photoStr = getSafePhotoUrl(first);
                  final photoBytes = getSafePhotoBytes(first);

                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF22C55E),
                        width: 2.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF22C55E).withValues(alpha: 0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: Colors.grey.shade200,
                          backgroundImage: photoBytes != null
                              ? MemoryImage(photoBytes)
                              : (photoStr.isNotEmpty ? NetworkImage(photoStr) : null),
                          child: (photoBytes == null && photoStr.isEmpty)
                              ? const Icon(Icons.person, size: 30, color: Colors.grey)
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Colors.black87,
                                ),
                              ),
                              if (pAge.isNotEmpty || pDistrict.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  [if (pAge.isNotEmpty) "Age: $pAge", if (pDistrict.isNotEmpty) "Location: $pDistrict"].join(" | "),
                                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                                ),
                              ],
                              if (pClan.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  "Clan: $pClan",
                                  style: const TextStyle(
                                    color: Color(0xFF1E3A8A),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
            ],

            // Kinship Relationship Title
            const Text(
              "Kinship Relationship",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 10),

            // ₹29 Lifetime Unlock Golden/Amber Paywall Card
            InkWell(
              onTap: () {
                // Trigger Cashfree ₹29 Payment SDK
                PublicHubCashfreePaywallSheet.show(context);
              },
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: const Color(
                    0xFFD97706,
                  ).withValues(alpha: 0.2), // Amber/Brown shade
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFD97706),
                    width: 1.2,
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock, color: Color(0xFFB45309), size: 20),
                    SizedBox(width: 8),
                    Text(
                      "₹29 അടച്ച് അൺലോക്ക് ചെയ്യാം",
                      style: TextStyle(
                        color: Color(0xFFB45309),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Section Header
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "പൊതു പ്രൊഫൈലുകൾ (Public Profiles)",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (_isLoading && _profiles.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32.0),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (!_isLoading && _profiles.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: Text(
                    "അപ്രൂവ് ചെയ്ത പ്രൊഫൈലുകൾ ലഭ്യമല്ല",
                    style: TextStyle(
                      color: Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              )
            else
              Builder(
                builder: (context) {
                  final list = _profiles;
                  final bannerCount = list.length ~/ 4;
                  final totalCount = list.length + bannerCount + (_isLoadingMore ? 1 : 0);

                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: totalCount,
                    itemBuilder: (context, index) {
                      // Bottom infinite scroll loading indicator
                      if (_isLoadingMore && index == totalCount - 1) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        );
                      }

                      // In-feed sponsored banner card every 4 or 5 profiles
                      if ((index + 1) % 5 == 0) {
                        return SponsoredBannerCard(
                          itemIndex: index,
                          margin: const EdgeInsets.symmetric(vertical: 8),
                        );
                      }

                      final profileIndex = index - ((index + 1) ~/ 5);
                      if (profileIndex >= list.length) {
                        return const SizedBox.shrink();
                      }
                      return PublicProfileCard(profile: list[profileIndex]);
                    },
                  );
                },
              ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: const Color(0xFF1E3A8A),
        unselectedItemColor: Colors.grey,
        onTap: (idx) {
          setState(() => _currentIndex = idx);
          if (idx == 1) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const MoietyCheckerScreen(isGuest: true),
              ),
            ).then((_) {
              if (mounted) setState(() => _currentIndex = 0);
            });
          } else if (idx == 2) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const FamilyRegistrationScreen(),
              ),
            ).then((_) {
              if (mounted) setState(() => _currentIndex = 0);
            });
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.public),
            label: "Public Hub",
          ),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: "Checker"),
          BottomNavigationBarItem(
            icon: Icon(Icons.account_tree_outlined),
            activeIcon: Icon(Icons.account_tree),
            label: "Family Tree",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.campaign_outlined),
            activeIcon: Icon(Icons.campaign),
            label: "Direct Ads",
          ),
        ],
      ),
    );
  }

  Widget _buildSmallDesk({
    required String title,
    required Color color,
    required IconData icon,
    required Color iconColor,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 75,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                  color: Colors.black87,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PublicProfileCard extends StatelessWidget {
  final Map<String, dynamic> profile;
  const PublicProfileCard({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    final docId = (profile['id'] ?? profile['uid'] ?? profile['user_id'] ?? '').toString();
    final docName = (profile['full_name'] ?? profile['name'] ?? profile['first_name'] ?? '').toString();
    if (docName.toLowerCase().contains('maya') || docId.toLowerCase().contains('maya') || kDebugMode) {
      debugPrint('[PublicProfileCard DEBUG] Profile "$docName" ($docId):');
      debugPrint('  photo keys: photoUrl=${profile['photoUrl']}, photo_url=${profile['photo_url']}, imageUrl=${profile['imageUrl']}, image_url=${profile['image_url']}, photoBase64=${profile['photoBase64'] != null ? "<base64 len=${profile['photoBase64']?.toString().length}>" : null}, imageBytes=${profile['imageBytes'] != null}, avatar=${profile['avatar']}');
      debugPrint('  all document keys: ${profile.keys.toList()}');
    }

    final bool isApproved =
        profile['is_approved'] == true ||
        profile['is_approved']?.toString().toLowerCase() == 'true' ||
        (profile['registration_status'] ?? '').toString().toLowerCase() ==
            'approved' ||
        (profile['account_status'] ?? '').toString().toLowerCase() ==
            'approved' ||
        (profile['verification_status'] ?? '').toString().toLowerCase() ==
            'approved' ||
        (profile['approval_status'] ?? '').toString().toLowerCase() ==
            'approved';

    // 🔴 Hide completely if not approved
    if (!isApproved) {
      return const SizedBox.shrink();
    }

    UserProfile? userProfile;
    try {
      userProfile = UserProfile.fromMap(profile);
    } catch (_) {}

    return UniversalProfileCard(
      profile: userProfile,
      rawProfileData: profile,
      isGuest: true,
      onRegisterLogin: () {
        PublicHubCashfreePaywallSheet.show(context);
      },
    );
  }
}
