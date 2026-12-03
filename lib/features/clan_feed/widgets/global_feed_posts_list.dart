import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/widgets/unified_like_button.dart';
import '../../../core/widgets/unified_comment_bar.dart';
import '../../../core/services/local_cache_service.dart';
import '../../../core/services/post_interaction_service.dart';
import '../../../core/services/tharavadu_feed_service.dart';
import '../audio_player_widget.dart';
import 'inline_feed_video_player.dart';

class GlobalFeedPostsList extends StatefulWidget {
  final String selectedFilter;

  const GlobalFeedPostsList({
    super.key,
    this.selectedFilter = 'all',
  });

  @override
  State<GlobalFeedPostsList> createState() => _GlobalFeedPostsListState();
}

class _GlobalFeedPostsListState extends State<GlobalFeedPostsList> {
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _feedSubscription;
  List<Map<String, dynamic>> _posts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    PostInteractionService.instance.addListener(_onInteractionsUpdated);
    _fetchFeedPosts();
    _subscribeToFeedRealtime();
    // Trigger 7-day TTL auto-deletion cleanup
    TharavaduFeedService.instance.purgeExpiredPosts();
  }

  @override
  void didUpdateWidget(covariant GlobalFeedPostsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedFilter != widget.selectedFilter) {
      _fetchFeedPosts();
    }
  }

  @override
  void dispose() {
    PostInteractionService.instance.removeListener(_onInteractionsUpdated);
    _feedSubscription?.cancel();
    super.dispose();
  }

  void _onInteractionsUpdated() {
    if (mounted) {
      setState(() {
        _sortPosts(_posts);
      });
    }
  }

  void _subscribeToFeedRealtime() {
    // Spark Plan Optimization: Removed live .snapshots() stream to prevent billing exhaustion.
  }

  Future<void> _fetchFeedPosts() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('tharavadu_posts')
          .orderBy('created_at', descending: true)
          .limit(20)
          .get(const GetOptions(source: Source.serverAndCache));

      final allFetched = snap.docs.map((d) {
        final data = Map<String, dynamic>.from(d.data());
        data['id'] = d.id;
        return data;
      }).toList();

      final me = MockData().currentUser;
      final myTharavaduId =
          (me?.tharavaduId != 0 ? me?.tharavaduId : me?.motherClanId) ?? 0;
      final myUserId = FirebaseAuth.instance.currentUser?.uid ?? me?.id ?? '';
      final now = DateTime.now();

      final filteredPosts = allFetched.where((p) {
        final pAuthorId = (p['author_id'] ?? p['user_id'] ?? '').toString();
        if (pAuthorId.isNotEmpty && LocalCacheService.instance.isProfileDeleted(pAuthorId)) return false;
        if (p['is_deleted'] == true || p['status'] == 'deleted') return false;
        final isAuthor = pAuthorId.isNotEmpty && pAuthorId == myUserId;

        // 1. Enforce 7-Day TTL (Auto-deletion mechanism)
        final expiresAtStr = p['expires_at']?.toString();
        if (expiresAtStr != null && expiresAtStr.isNotEmpty) {
          final expDt = DateTime.tryParse(expiresAtStr);
          if (expDt != null && now.isAfter(expDt)) return false; // Expired
        } else {
          final createdStr = p['created_at']?.toString();
          if (createdStr != null && createdStr.isNotEmpty) {
            final crDt = DateTime.tryParse(createdStr);
            if (crDt != null && now.difference(crDt).inDays >= 7) return false;
          }
        }

        final rawVis = (p['visibility'] ?? p['privacy_level'] ?? 'public')
            .toString()
            .toLowerCase()
            .trim();
        final pMoiety = (p['moiety'] ?? '').toString().toLowerCase().trim();

        // 2. Filter by Active Hub/Moiety Tab (Panthi, Bandhu, Guest Hub, All)
        if (widget.selectedFilter == 'panthi') {
          return rawVis == 'panthi' || pMoiety == 'panthi';
        }
        if (widget.selectedFilter == 'bandhu') {
          return rawVis == 'bandhu' || pMoiety == 'bandhu';
        }
        if (widget.selectedFilter == 'guest_hub') {
          return rawVis == 'guest_hub' || rawVis == 'guest_only' || rawVis == 'public';
        }

        // 'all' Feed Tab:
        if (isAuthor) return true;
        if (rawVis == 'public' || rawVis == 'guest_hub') return true;

        if (rawVis == 'members_only' || rawVis == 'tharavadu_only') {
          final pClanId = int.tryParse(
                p['clan_id']?.toString() ??
                    p['tharavadu_id']?.toString() ??
                    '0',
              ) ??
              0;
          final pTag = (p['tharavadu_tag'] ?? p['tharavadu_name'] ?? '').toString().toLowerCase().trim();

          bool isMember = false;
          if (pClanId != 0) {
            if (myTharavaduId != 0 && pClanId == myTharavaduId) isMember = true;
            if (me != null && (me.motherClanId == pClanId || me.fatherClanId == pClanId || me.tharavaduId == pClanId)) {
              isMember = true;
            }
          }
          if (!isMember && pTag.isNotEmpty && me != null) {
            final uNames = [
              me.tharavaduName.toLowerCase().trim(),
              (me.motherTharavadu ?? '').toLowerCase().trim(),
              (me.mothersTarawad ?? '').toLowerCase().trim(),
              (me.fatherTharavadu ?? '').toLowerCase().trim(),
            ];
            for (final uName in uNames) {
              if (uName.isNotEmpty && (uName == pTag || pTag.contains(uName) || uName.contains(pTag))) {
                isMember = true;
                break;
              }
            }
          }
          return isMember;
        }

        return true;
      }).toList();

      // Pre-fetch interactions for real-time like counts
      for (final p in filteredPosts) {
        final id = p['id']?.toString() ?? '';
        if (id.isNotEmpty) {
          PostInteractionService.instance.fetchInteractions(id);
        }
      }

      // 3. Smart Sorting: Highest likes appear first; if tied, sort by latest timestamp
      _sortPosts(filteredPosts);

      if (mounted) {
        setState(() {
          _posts = filteredPosts;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading feed posts: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _sortPosts(List<Map<String, dynamic>> list) {
    list.sort((a, b) {
      final idA = a['id']?.toString() ?? '';
      final idB = b['id']?.toString() ?? '';
      final likesCountA = (a['likes_count'] as int?) ?? 0;
      final likesCountB = (b['likes_count'] as int?) ?? 0;
      final serviceLikesA = PostInteractionService.instance.getLikeCount(idA);
      final serviceLikesB = PostInteractionService.instance.getLikeCount(idB);
      final totalLikesA = serviceLikesA > likesCountA ? serviceLikesA : likesCountA;
      final totalLikesB = serviceLikesB > likesCountB ? serviceLikesB : likesCountB;

      // Primary: Highest likes first
      if (totalLikesB != totalLikesA) {
        return totalLikesB.compareTo(totalLikesA);
      }

      // Secondary: Latest timestamp first
      final dtA = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      final dtB = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      return dtB.compareTo(dtA);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFF000080)),
        ),
      );
    }

    if (_posts.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF000080).withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.forum_outlined,
                    size: 48,
                    color: Color(0xFF000080),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  widget.selectedFilter == 'panthi'
                      ? 'പന്തി ഹബ് ഫീഡ് (Panthi Hub)'
                      : (widget.selectedFilter == 'bandhu'
                          ? 'ബന്ധു ഹബ് ഫീഡ് (Bandhu Hub)'
                          : (widget.selectedFilter == 'guest_hub'
                              ? 'ഗെസ്റ്റ് ഹബ് ഫീഡ് (Guest Hub)'
                              : 'തറവാട് കമ്മ്യൂണിറ്റി ഫീഡ്')),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.selectedFilter == 'guest_hub'
                      ? 'സന്ദർശകർക്കും അതിഥികൾക്കുമായി പങ്കുവെച്ച വിശേഷങ്ങൾ ഇവിടെ കാണാം.'
                      : 'ഈ വിഭാഗത്തിൽ ഇതുവരെ പുതിയ പോസ്റ്റുകൾ ഒന്നും വന്നിട്ടില്ല. താഴെയുള്ള (+) ബട്ടൺ ടാപ്പ് ചെയ്ത് പുതിയ പോസ്റ്റ് ചേർക്കാം.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade600,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          if (index.isOdd) {
            return const SizedBox(height: 12);
          }
          final postIndex = index ~/ 2;
          final post = _posts[postIndex];
          return _buildFeedPostCard(post);
        }, childCount: _posts.length * 2 - 1),
      ),
    );
  }

  Widget _buildFeedPostCard(Map<String, dynamic> post) {
    final postId = post['id']?.toString() ?? '';
    final senderName = post['sender_name']?.toString() ?? 'അംഗം';
    final senderPhoto = post['sender_photo']?.toString() ?? '';
    final tharavaduTag = (post['tharavadu_tag'] ?? post['tharavadu_name'] ?? '').toString();
    final moiety = (post['moiety'] ?? '').toString().toLowerCase();
    final text = (post['text'] ?? post['content'] ?? '').toString();
    final mediaUrl = post['media_url']?.toString();
    final mediaType = (post['media_type'] ?? '').toString().toLowerCase();
    final isVideo = post['is_video'] == true || mediaType == 'video';
    final audioUrl = post['audio_url']?.toString() ?? (mediaType == 'audio' ? mediaUrl : null);
    final isPhoto = !isVideo &&
        (mediaType == 'photo' ||
            mediaType == 'image' ||
            (mediaUrl != null &&
                !mediaUrl.endsWith('.m4a') &&
                !mediaUrl.endsWith('.mp3') &&
                !mediaUrl.endsWith('.mp4')));
    final visibility = post['visibility']?.toString() ?? 'public';

    // Format timestamp
    String timeStr = '';
    final rawDate = post['created_at']?.toString();
    if (rawDate != null) {
      final dt = DateTime.tryParse(rawDate);
      if (dt != null) {
        timeStr = DateFormat('hh:mm a · dd MMM').format(dt.toLocal());
      }
    }

    final me = MockData().currentUser;
    final myUserId = FirebaseAuth.instance.currentUser?.uid ?? me?.id ?? '';
    final isPanthi = moiety == 'panthi';
    final isBandhu = moiety == 'bandhu';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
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
          // 1. Post Header: User Profile Picture + Name + Tharavadu Tag + Moiety + Time
          Padding(
            padding: const EdgeInsets.only(top: 14, left: 14, right: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Profile Picture (Feature 1)
                CircleAvatar(
                  radius: 22,
                  backgroundColor: const Color(0xFF000080).withValues(alpha: 0.1),
                  backgroundImage: senderPhoto.startsWith('http')
                      ? CachedNetworkImageProvider(senderPhoto)
                      : null,
                  child: !senderPhoto.startsWith('http')
                      ? const Icon(
                          Icons.person,
                          color: Color(0xFF000080),
                          size: 22,
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              senderName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                                color: Color(0xFF0F172A),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _buildVisibilityBadge(visibility),
                        ],
                      ),
                      const SizedBox(height: 3),
                      // Tharavadu Tag & Moiety Badge Row (Feature 1)
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (tharavaduTag.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF000080).withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFF000080).withValues(alpha: 0.15),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.home_work_outlined,
                                    size: 11,
                                    color: Color(0xFF000080),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    tharavaduTag,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF000080),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (isPanthi || isBandhu)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isPanthi ? Colors.teal.shade50 : Colors.indigo.shade50,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isPanthi ? 'പന്തി (Panthi)' : 'ബന്ധു (Bandhu)',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isPanthi ? Colors.teal.shade800 : Colors.indigo.shade800,
                                ),
                              ),
                            ),
                          if (timeStr.isNotEmpty)
                            Text(
                              timeStr,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if ((post['author_id'] ?? post['user_id']) == myUserId)
                  GestureDetector(
                    onTap: () => _confirmAndDeletePost(post),
                    child: Container(
                      margin: const EdgeInsets.only(left: 4),
                      padding: const EdgeInsets.all(4),
                      child: const Icon(
                        Icons.delete_outline,
                        size: 20,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // 2. Post Text Content
          if (text.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 14.5,
                  color: Color(0xFF334155),
                  height: 1.45,
                ),
              ),
            ),
          ] else
            const SizedBox(height: 8),

          // 3. Rich Media: Photos and Short Videos (Feature 3)
          if (isVideo && mediaUrl != null && mediaUrl.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: InlineFeedVideoPlayer(
                videoUrl: mediaUrl,
                isLocalFile: !mediaUrl.startsWith('http'),
              ),
            ),
            const SizedBox(height: 8),
          ] else if (isPhoto && mediaUrl != null && mediaUrl.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: mediaUrl.startsWith('http')
                    ? CachedNetworkImage(
                        imageUrl: mediaUrl,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: 220,
                        placeholder: (context, url) => Container(
                          height: 220,
                          color: Colors.grey.shade100,
                          child: const Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                        errorWidget: (context, url, error) => const SizedBox.shrink(),
                      )
                    : Image.file(
                        File(mediaUrl),
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: 220,
                        errorBuilder: (context, error, stackTrace) =>
                            const SizedBox.shrink(),
                      ),
              ),
            ),
            const SizedBox(height: 8),
          ],

          // Attached Audio
          if (audioUrl != null && audioUrl.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: AudioPlayerWidget(audioUrl: audioUrl),
            ),
            const SizedBox(height: 8),
          ],

          const Divider(height: 1, color: Color(0xFFF1F5F9)),

          // 4. Interactive Likes, Comments & Share Bar (Feature 5)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                // Unified Like Button (Optimistic + Realtime Firestore/Supabase Sync)
                UnifiedLikeButton(
                  postId: postId,
                  userId: myUserId,
                  iconSize: 20,
                  onLiked: () {
                    final newCount = PostInteractionService.instance.getLikeCount(postId);
                    TharavaduFeedService.instance.updatePostLikeCount(postId, newCount);
                  },
                ),
                const SizedBox(width: 20),
                // Unified Comment Bar (Real-time live comments sheet)
                UnifiedCommentBar(
                  postId: postId,
                  iconSize: 20,
                ),
                const Spacer(),
                // Share Button
                GestureDetector(
                  onTap: () {
                    final shareText = StringBuffer();
                    if (senderName.isNotEmpty) {
                      shareText.write('$senderName പങ്കുവെച്ച കുറിപ്പ് (Kurichiyar Tharavadu Feed):\n');
                    }
                    if (text.isNotEmpty) {
                      shareText.write('$text\n');
                    }
                    if (mediaUrl != null && mediaUrl.isNotEmpty) {
                      shareText.write('\nമീഡിയ ലിങ്ക്: $mediaUrl');
                    }
                    Share.share(shareText.toString());
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.share_outlined, size: 18, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        'പങ്കുവെക്കുക',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVisibilityBadge(String visibility) {
    Color bg;
    Color fg;
    String label;
    IconData icon;

    switch (visibility.toLowerCase().trim()) {
      case 'panthi':
        bg = Colors.teal.shade50;
        fg = Colors.teal.shade800;
        label = 'പന്തി ഹബ്';
        icon = Icons.shield_outlined;
        break;
      case 'bandhu':
        bg = Colors.indigo.shade50;
        fg = Colors.indigo.shade800;
        label = 'ബന്ധു ഹബ്';
        icon = Icons.diversity_3_outlined;
        break;
      case 'guest_hub':
      case 'guest_only':
      case 'guest_allowed':
        bg = Colors.orange.shade50;
        fg = Colors.deepOrange.shade800;
        label = 'ഗെസ്റ്റ് ഹബ്';
        icon = Icons.explore_outlined;
        break;
      case 'members_only':
      case 'tharavadu_only':
        bg = Colors.amber.shade50;
        fg = const Color(0xFF854D0E);
        label = 'തറവാട്ടുകാർക്ക് മാത്രം';
        icon = Icons.lock_outline;
        break;
      case 'all_tharavadus':
      case 'public':
      default:
        bg = Colors.blue.shade50;
        fg = const Color(0xFF000080);
        label = 'എല്ലാവർക്കും';
        icon = Icons.public;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: fg.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: fg),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmAndDeletePost(Map<String, dynamic> post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.delete_forever, color: Colors.red),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'പോസ്റ്റ് ഡിലീറ്റ് ചെയ്യുക',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: const Text(
          'ഈ പോസ്റ്റ് ഡിലീറ്റ് ചെയ്യണോ? (Are you sure you want to delete this post?)',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('റദ്ദാക്കുക', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ഡിലീറ്റ് ചെയ്യുക', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final postId = post['id']?.toString();
      if (postId != null) {
        setState(() {
          _posts.removeWhere((p) => p['id']?.toString() == postId);
        });

        try {
          await FirebaseFirestore.instance
              .collection('tharavadu_posts')
              .doc(postId)
              .delete();
        } catch (_) {}

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('പോസ്റ്റ് വിജയകരമായി ഡിലീറ്റ് ചെയ്തു.'),
              backgroundColor: Color(0xFF000080),
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    }
  }
}
