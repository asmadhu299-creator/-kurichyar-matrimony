import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../../core/backend/canonical_identity.dart';
import '../../core/models/models.dart';
import '../../core/theme/subscription_theme.dart';
import '../../core/services/email_registration_lookup.dart';
import '../../core/services/profile_email_lookup_helper.dart';
import '../../core/services/session_identity_guard.dart';
import '../../core/utils/mock_data.dart';
import '../../core/utils/photo_helper.dart';
import '../../features/clan_feed/tharavadu_list.dart';
import '../../widgets/profile/profile_header_widget.dart';
import '../../widgets/profile/profile_matrimony_card_widget.dart';
import '../../widgets/profile/profile_digipin_card_widget.dart';
import '../../widgets/profile/profile_actions_widget.dart';
import '../../core/services/support_contact_service.dart';
import '../../widgets/profile/profile_details_sections_widget.dart';

class ProfileTab extends StatefulWidget {
  final VoidCallback onLoggedOut;
  const ProfileTab({super.key, required this.onLoggedOut});
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  UserProfile? _myProfile;
  int _likes = 0;
  int _comments = 0;
  final GlobalKey _gk = GlobalKey();
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _firestoreProfileSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _likesSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _commentsSub;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _firestoreProfileSub?.cancel();
    _likesSub?.cancel();
    _commentsSub?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final fbUser = Firebase.apps.isNotEmpty
          ? FirebaseAuth.instance.currentUser
          : null;
      final prefs = await SharedPreferences.getInstance();
      final memUser = MockData().currentUser;
      final bool memMatches = memUser != null &&
          (fbUser == null ||
              SessionIdentityGuard.profileMatchesFirebaseUser(memUser, fbUser));
      if (!memMatches && memUser != null) {
        MockData().clearCurrentUserMemory();
      }
      final me = memMatches ? memUser : null;
      if (mounted) {
        setState(() => _myProfile = me);
      }

      final canUsePrefsEmail = fbUser == null ||
          SessionIdentityGuard.matchesCachedOwner(
            prefs,
            uid: fbUser.uid,
            email: fbUser.email,
          );
      final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
        fbUser?.email ??
            me?.email ??
            (canUsePrefsEmail
                ? (prefs.getString('pending_user_email') ??
                    prefs.getString('auth_user_email'))
                : null),
      );
      final canonicalUid = CanonicalIdentity.resolveEmailUid(
        email: cleanEmail,
        fallbackUid: me?.id ?? fbUser?.uid,
        rawData: me?.rawProfileData,
      );
      final uid = canonicalUid.isNotEmpty
          ? canonicalUid
          : (fbUser?.uid ?? me?.id ?? '');
      final lookupUid = (fbUser?.uid ?? '').trim().isNotEmpty
          ? fbUser!.uid.trim()
          : uid;

      if (uid.isEmpty && cleanEmail.isEmpty) return;

      // Non-destructive profile resolution strictly scoped to active UID & normalized email
      try {
        final outcome = await EmailRegistrationLookup.resolveMatrimonial(
          db: FirebaseFirestore.instance,
          prefs: prefs,
          uid: lookupUid.isNotEmpty ? lookupUid : null,
          rawEmail: cleanEmail.isNotEmpty ? cleanEmail : null,
        );

        final freshData = outcome.bestProfile;
        if (freshData != null &&
            freshData.isNotEmpty &&
            SessionIdentityGuard.profileMapMatchesIdentity(
              freshData,
              uid: uid,
              email: cleanEmail,
            )) {
          final existingMap = _myProfile?.toMap() ?? me?.toMap() ?? {};
          final mergedMap = <String, dynamic>{...existingMap};

          freshData.forEach((k, v) {
            if (v != null) {
              final vStr = v.toString().trim();
              if (vStr.isNotEmpty && vStr != 'null' && vStr != 'undefined') {
                mergedMap[k] = v;
              }
            }
          });

          final updatedProfile = UserProfile.fromMap(mergedMap);
          if (SessionIdentityGuard.profileMatchesIdentity(
            updatedProfile,
            uid: uid,
            email: cleanEmail,
          )) {
            if (mounted) {
              setState(() => _myProfile = updatedProfile);
            }
            MockData().syncProfileData(
              updatedProfile,
              allowAssignCurrentUser: true,
            );
          }
        }
      } catch (err) {
        debugPrint('ProfileTab profile load notice: $err');
      }

      await _fetchLikesAndCommentsCount(uid: uid, email: cleanEmail, fallbackId: me?.id);
    } catch (_) {}
  }

  Future<void> _fetchLikesAndCommentsCount({
    required String uid,
    required String email,
    String? fallbackId,
  }) async {
    try {
      final targetKeys = <String>{
        if (uid.isNotEmpty) uid,
        if (email.isNotEmpty) email,
        if (fallbackId != null && fallbackId.isNotEmpty) fallbackId,
      }.toList();

      if (targetKeys.isEmpty) return;

      final likesSnap = await FirebaseFirestore.instance
          .collection('profile_card_likes')
          .where('profile_id', whereIn: targetKeys.take(10).toList())
          .limit(100)
          .get(const GetOptions(source: Source.serverAndCache));

      if (mounted) {
        setState(() => _likes = likesSnap.docs.length);
      }

      final commentsSnap = await FirebaseFirestore.instance
          .collection('profile_card_comments')
          .where('profile_id', whereIn: targetKeys.take(10).toList())
          .limit(100)
          .get(const GetOptions(source: Source.serverAndCache));

      if (mounted) {
        setState(() => _comments = commentsSnap.docs.length);
      }
    } catch (_) {}
  }

  /// Shows tharavad-wise breakdown of likes.
  void _showLikesSheet(BuildContext context, String profileId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TharavadLikesSheet(profileId: profileId),
    );
  }

  /// Shows all comments grouped by tharavad.
  void _showCommentsSheet(BuildContext context, String profileId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TharavadCommentsSheet(profileId: profileId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeUser = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser
        : null;
    final rawMe = _myProfile ?? MockData().currentUser;
    final me = (rawMe != null &&
            (activeUser == null ||
                SessionIdentityGuard.profileMatchesFirebaseUser(rawMe, activeUser)))
        ? rawMe
        : null;
    if (me == null) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }
    final st = SubscriptionTheme(
      SubscriptionTheme.parse(
        me.subscriptionTier == SubscriptionTier.tier2
            ? 'gold'
            : me.subscriptionTier == SubscriptionTier.tier3
            ? 'diamond'
            : 'free',
      ),
    );

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              ProfileHeaderWidget(
                me: me,
                subTheme: st,
                onProfileUpdated: (up) => setState(() => _myProfile = up),
              ),
              const SizedBox(height: 16),
              ProfileMatrimonyCardWidget(
                me: me,
                totalProfileLikes: _likes,
                totalComments: _comments,
                globalKey: _gk,
                onLikesTap: () => _showLikesSheet(context, me.id),
                onCommentsTap: () => _showCommentsSheet(context, me.id),
              ),
              const SizedBox(height: 16),
              ProfileDigipinCardWidget(
                me: me,
                onRefresh: _loadData,
              ),
              const SizedBox(height: 16),
              ProfileDetailsSectionsWidget(me: me),
              const SizedBox(height: 16),
              ListenableBuilder(
                listenable: SupportContactService.instance,
                builder: (context, _) => ProfileActionsWidget(
                  me: me,
                  grievanceEmail: SupportContactService.instance.email,
                  onLoggedOut: widget.onLoggedOut,
                  onProfileUpdated: (up) => setState(() => _myProfile = up),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Likes Breakdown Sheet ────────────────────────────────────────────────────

class _TharavadLikesSheet extends StatefulWidget {
  final String profileId;
  const _TharavadLikesSheet({required this.profileId});
  @override
  State<_TharavadLikesSheet> createState() => _TharavadLikesSheetState();
}

class _TharavadLikesSheetState extends State<_TharavadLikesSheet> {
  Map<String, int> _byTharavad = {};
  int _total = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('profile_card_likes')
          .where('profile_id', isEqualTo: widget.profileId)
          .get();

      final Map<String, int> grouped = {};
      for (final doc in snap.docs) {
        final row = doc.data();
        final tharavadId = row['tharavad_id'];
        final clanName = tharavadId != null
            ? (getClanById(tharavadId is int ? tharavadId : int.tryParse('$tharavadId') ?? 0)?.name ??
                  row['tharavad_name']?.toString() ??
                  'Unknown')
            : (row['tharavad_name']?.toString() ?? 'Unknown');
        grouped[clanName] = (grouped[clanName] ?? 0) + 1;
      }
      final sorted = Map.fromEntries(
        grouped.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
      );
      if (mounted) {
        setState(() {
          _byTharavad = sorted;
          _total = snap.docs.length;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      maxChildSize: 0.88,
      minChildSize: 0.35,
      builder: (_, sc) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            _SheetHandle(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.star_purple500, color: Color(0xFF5C3E00)),
                  const SizedBox(width: 10),
                  Text(
                    'Likes by Tharavad',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF5C3E00),
                    ),
                  ),
                  const Spacer(),
                  _CountBadge(count: _total),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _byTharavad.isEmpty
                  ? const _EmptyState(message: 'No likes yet.')
                  : ListView.separated(
                      controller: sc,
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 16,
                      ),
                      itemCount: _byTharavad.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final entry = _byTharavad.entries.elementAt(i);
                        return ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFFFF8E1),
                            child: Icon(
                              Icons.home_work_rounded,
                              color: Color(0xFF5C3E00),
                              size: 18,
                            ),
                          ),
                          title: Text(
                            entry.key,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF5C3E00),
                            ),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade100,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.amber.shade400),
                            ),
                            child: Text(
                              '${entry.value} ❤️',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF5C3E00),
                                fontSize: 13,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Comments Breakdown Sheet ─────────────────────────────────────────────────

class _TharavadCommentsSheet extends StatefulWidget {
  final String profileId;
  const _TharavadCommentsSheet({required this.profileId});
  @override
  State<_TharavadCommentsSheet> createState() => _TharavadCommentsSheetState();
}

class _TharavadCommentsSheetState extends State<_TharavadCommentsSheet> {
  List<Map<String, dynamic>> _commentsList = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('profile_card_comments')
          .where('profile_id', isEqualTo: widget.profileId)
          .get();

      final list = snap.docs.map((d) {
        final data = Map<String, dynamic>.from(d.data());
        data['id'] = d.id;
        return data;
      }).toList();

      list.sort((a, b) {
        final aTime = a['created_at']?.toString() ?? '';
        final bTime = b['created_at']?.toString() ?? '';
        return bTime.compareTo(aTime);
      });

      if (mounted) {
        setState(() {
          _commentsList = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _tharavadLabel(Map<String, dynamic> c) {
    final id = c['tharavad_id'];
    if (id != null) {
      final clan = getClanById(id as int);
      if (clan != null) return clan.name;
    }
    return c['tharavad_name']?.toString() ?? '';
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      maxChildSize: 0.92,
      minChildSize: 0.4,
      builder: (_, sc) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            _SheetHandle(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.comment_rounded, color: Color(0xFF5C3E00)),
                  const SizedBox(width: 10),
                  Text(
                    'Profile Comments',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF5C3E00),
                    ),
                  ),
                  const Spacer(),
                  _CountBadge(count: _commentsList.length),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _commentsList.isEmpty
                  ? const _EmptyState(message: 'No comments yet.')
                  : ListView.separated(
                      controller: sc,
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 16,
                      ),
                      itemCount: _commentsList.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final c = _commentsList[i];
                        final name =
                            c['commenter_name']?.toString() ?? 'Anonymous';
                        final text = c['comment_text']?.toString() ?? '';
                        final photo = c['commenter_photo']?.toString() ?? '';
                        final tharavad = _tharavadLabel(c);
                        final rawTs = c['created_at']?.toString() ?? '';
                        final ts = DateTime.tryParse(rawTs);
                        final timeStr = ts != null
                            ? DateFormat(
                                'dd MMM yyyy • hh:mm a',
                              ).format(ts.toLocal())
                            : '';

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundImage: getSafeImageProvider(photo),
                                backgroundColor: Colors.amber.shade100,
                                child: getSafeImageProvider(photo) == null
                                    ? Text(
                                        name.isNotEmpty
                                            ? name[0].toUpperCase()
                                            : '?',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF5C3E00),
                                        ),
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                name,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14,
                                                  color: Color(0xFF5C3E00),
                                                ),
                                              ),
                                              if (tharavad.isNotEmpty)
                                                Text(
                                                  tharavad,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        Colors.amber.shade700,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          timeStr,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      text,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Colors.black87,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Shared helper widgets ────────────────────────────────────────────────────

class _SheetHandle extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 6),
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: Colors.grey.shade300,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final int count;
  const _CountBadge({required this.count});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.amber.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade400),
      ),
      child: Text(
        '$count',
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          color: Color(0xFF5C3E00),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String message;
  const _EmptyState({required this.message});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.chat_bubble_outline, size: 48, color: Colors.grey),
          const SizedBox(height: 12),
          Text(
            message,
            style: const TextStyle(color: Colors.grey, fontSize: 16),
          ),
        ],
      ),
    );
  }
}
