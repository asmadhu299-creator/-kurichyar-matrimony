import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../models/person_model.dart';
import '../../../../core/utils/mock_data.dart';
import '../../../../core/models/models.dart';
import '../../../../core/services/local_cache_service.dart';
import '../../../../core/utils/photo_helper.dart';
import '../../../../core/widgets/watermarked_image.dart';
import '../../../../core/widgets/fullscreen_image_viewer.dart';
import '../widgets/create_tharavadu_status_sheet.dart';

class GuestStatusPage extends StatefulWidget {
  final PersonModel? currentUser;
  const GuestStatusPage({super.key, this.currentUser});

  @override
  State<GuestStatusPage> createState() => _GuestStatusPageState();
}

class _GuestStatusPageState extends State<GuestStatusPage> {
  // നിലവിൽ ലോഗിൻ ചെയ്തിട്ടുണ്ടോ എന്ന് പരിശോധിക്കാൻ
  PersonModel? get currentUser => widget.currentUser ?? _resolvedCurrentUser;

  PersonModel? get _resolvedCurrentUser {
    try {
      if (Firebase.apps.isNotEmpty) {
        final authUser = FirebaseAuth.instance.currentUser;
        final uid = authUser?.uid;

        if (uid != null && uid.isNotEmpty) {
          return PersonModel(
            id: uid,
            name: authUser?.displayName ?? 'കുടുംബാംഗം',
            photoUrl: authUser?.photoURL,
            tharavadu: 'കുറിച്ച്യർ തറവാട്',
            isTreeLinked: true,
          );
        }
      }
    } catch (_) {}

    final mock = MockData().currentUser;
    if (mock != null && mock.id.isNotEmpty) {
      return PersonModel(
        id: mock.id,
        name: mock.name,
        photoUrl: mock.photoUrl,
        tharavadu: mock.lineageDetails.tharavaduName.isNotEmpty
            ? mock.lineageDetails.tharavaduName
            : 'കുറിച്ച്യർ തറവാട്',
        isTreeLinked: true,
      );
    }

    return null;
  }

  bool get isLoggedIn {
    final user = currentUser;
    return user != null && user.id.isNotEmpty;
  }

  // ഫാമിലി ട്രീയിലെ അംഗമാണോ എന്ന് പരിശോധിക്കുന്നു
  bool get isFamilyTreeMember => currentUser != null && currentUser!.isTreeLinked == true;

  // ലോക്കൽ ലൈക്ക് ട്രാക്കിംഗ് (റിയൽടൈം യുഐ അപ്ഡേറ്റ്)
  final Set<String> _likedStatusIds = {};
  final Map<String, int> _likeCounts = {};

  List<StatusPost> _statusPosts = [];
  Stream<QuerySnapshot>? _postsStream;

  @override
  void initState() {
    super.initState();
    try {
      if (Firebase.apps.isNotEmpty) {
        _postsStream = FirebaseFirestore.instance
            .collection('tharavadu_posts')
            .orderBy('created_at', descending: true)
            .limit(50)
            .snapshots();
      }
    } catch (e) {
      debugPrint('Firestore stream init exception: $e');
    }
  }

  // 1. ലൈക്ക് ചെയ്യാനുള്ള ഫംഗ്ഷൻ (എല്ലാവർക്കും സാധിക്കും)
  void handleLike(String statusId, [int initialCount = 0]) {
    setState(() {
      if (_likedStatusIds.contains(statusId)) {
        _likedStatusIds.remove(statusId);
        _likeCounts[statusId] = (_likeCounts[statusId] ?? (initialCount + 1)) - 1;
      } else {
        _likedStatusIds.add(statusId);
        _likeCounts[statusId] = (_likeCounts[statusId] ?? initialCount) + 1;
      }
    });

    toggleLikeOnDatabase(statusId);
  }

  /// ഡാറ്റാബേസിൽ ലൈക്ക് ടോഗിൾ ചെയ്യുന്നു
  Future<void> toggleLikeOnDatabase(String statusId) async {
    try {
      if (Firebase.apps.isNotEmpty) {
        final currentUserId = FirebaseAuth.instance.currentUser?.uid ??
            'guest_${DateTime.now().millisecondsSinceEpoch}';

        final ref = FirebaseFirestore.instance
            .collection('post_likes')
            .doc('${statusId}_$currentUserId');
        final doc = await ref.get();
        if (doc.exists) {
          await ref.delete();
          await FirebaseFirestore.instance
              .collection('tharavadu_posts')
              .doc(statusId)
              .update({
            'likes_count': FieldValue.increment(-1),
            'likes': FieldValue.arrayRemove([currentUserId]),
          });
        } else {
          await ref.set({
            'status_id': statusId,
            'user_id': currentUserId,
            'created_at': FieldValue.serverTimestamp(),
          });
          await FirebaseFirestore.instance
              .collection('tharavadu_posts')
              .doc(statusId)
              .update({
            'likes_count': FieldValue.increment(1),
            'likes': FieldValue.arrayUnion([currentUserId]),
          });
        }
      }
    } catch (e) {
      debugPrint('[toggleLikeOnDatabase Notice]: $e');
    }
  }

  // 2. സ്റ്റാറ്റസ് വെക്കാനുള്ള ബട്ടൺ ക്ലിക്ക് ചെയ്യുമ്പോൾ (ഫാമിലി മെമ്പേഴ്സിന് മാത്രം)
  void onAddStatusPressed(BuildContext context) {
    bool isFamilyMember = currentUser != null && currentUser!.isTreeLinked == true;

    if (isFamilyMember) {
      openCreateStatusSheet(context);
    } else {
      showFamilyMembershipRequiredDialog(context);
    }
  }

  // 🔒 ഫാമിലി ട്രീ അംഗമല്ലാത്തവർക്കുള്ള മുന്നറിയിപ്പ് ഡയലോഗ്
  void showFamilyMembershipRequiredDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.lock_outline, color: Color(0xFFC5A059)),
            SizedBox(width: 8),
            Expanded(
              child: Text("അനുമതിയില്ല"),
            ),
          ],
        ),
        content: const Text(
          "സ്റ്റാറ്റസുകൾ കാണാനും ലൈക്ക് ചെയ്യാനും എല്ലാവർക്കും സാധിക്കും. എന്നാൽ സ്റ്റാറ്റസ് പോസ്റ്റ് ചെയ്യാൻ കുടുംബവൃക്ഷത്തിൽ അംഗമായിരിക്കണം.",
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("ശരി"),
          ),
        ],
      ),
    );
  }

  // ✅ ഫാമിലി മെമ്പേഴ്സിന് സ്റ്റാറ്റസ് ഇടാനുള്ള വിൻഡോ (openCreateStatusSheet)
  void openCreateStatusSheet(BuildContext context) {
    CreateTharavaduStatusSheet.show(context).then((posted) {
      if (posted == true && mounted) {
        setState(() {});
      }
    });
  }

  /// 📱 ഓരോ സ്റ്റാറ്റസ് പോസ്റ്റും നിർമ്മിക്കുന്ന വിഡ്ജറ്റ്
  Widget buildStatusPostItem(StatusPost post) {
    final isLiked = _likedStatusIds.contains(post.id);
    final count = _likeCounts[post.id] ?? post.likesCount;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ഹെഡർ: പ്രൊഫൈൽ വിവരങ്ങൾ
          if (post.creatorName != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundImage: getSafeImageProvider(post.creatorPhotoUrl),
                    child: getSafeImageProvider(post.creatorPhotoUrl) == null
                        ? const Icon(Icons.person, size: 20)
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.creatorName ?? 'കുടുംബാംഗം',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      if (post.creatorTharavadu != null)
                        Text(
                          post.creatorTharavadu!,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF8C6D32)),
                        ),
                    ],
                  ),
                ],
              ),
            ),

          // സ്റ്റാറ്റസ് കണ്ടന്റ് / ഫോട്ടോ
          if (post.imageUrl.isNotEmpty || (post.imageBytes != null && post.imageBytes!.isNotEmpty))
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FullscreenImageViewer(
                      imageUrls: post.imageUrl.isNotEmpty ? [post.imageUrl] : const [],
                      imageBytes: post.imageBytes,
                    ),
                  ),
                );
              },
              child: WatermarkedImage(
                imageUrl: post.imageUrl,
                imageBytes: post.imageBytes,
                width: double.infinity,
                height: 220,
                fit: BoxFit.cover,
                placeholderIcon: Icons.photo_library_outlined,
              ),
            ),

          if (post.content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
              child: Text(
                post.content,
                style: const TextStyle(fontSize: 14, color: Colors.black87),
              ),
            ),

          // താഴെയുള്ള ആക്ഷൻ ബാർ (ലൈക്ക് എല്ലാവർക്കും ചെയ്യാം)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(
                    isLiked ? Icons.favorite : Icons.favorite_border,
                    color: isLiked ? Colors.red : Colors.grey,
                  ),
                  onPressed: () => handleLike(post.id, post.likesCount), // ✅ ലൈക്ക് വർക്ക് ചെയ്യും
                ),
                Text(
                  "$count ലൈക്കുകൾ",
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: isLiked ? Colors.red.shade700 : Colors.black87,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.share_outlined, size: 20, color: Colors.grey),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("ഗസ്റ്റ് പേജ് സ്റ്റാറ്റസുകൾ"),
        backgroundColor: const Color(0xFF0F1E36),
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // 🌿 തത്സമയ ഫീഡ് പോസ്റ്റുകളും ഫോട്ടോകളും (StreamBuilder for Guest Users)
          StreamBuilder<QuerySnapshot>(
            stream: _postsStream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: Color(0xFF0F1E36)),
                );
              }

              final docs = snapshot.data?.docs ?? [];
              final List<StatusPost> livePosts = [];
              final now = DateTime.now();

              for (final doc in docs) {
                try {
                  final data = doc.data() as Map<String, dynamic>;
                  final creatorId = (data['user_id'] ?? data['author_id'] ?? '').toString();
                  if (creatorId.isNotEmpty && LocalCacheService.instance.isProfileDeleted(creatorId)) continue;
                  if (data['is_deleted'] == true || data['status'] == 'deleted') continue;

                  // 7-day TTL check
                  final expStr = data['expires_at']?.toString();
                  if (expStr != null && expStr.isNotEmpty) {
                    final expDt = DateTime.tryParse(expStr);
                    if (expDt != null && now.isAfter(expDt)) continue;
                  }

                  final safeMedia = getSafePhotoUrl(data);
                  final mediaUrl = safeMedia.isNotEmpty ? safeMedia : null;
                  final postBytes = getSafePhotoBytes(data);
                  final isVideo = data['is_video'] == true || data['media_type'] == 'video';
                  final text = (data['text'] ?? data['content'] ?? data['caption'] ?? '').toString();
                  final senderName = (data['sender_name'] ??
                          data['author_name'] ??
                          data['creator_name'] ??
                          'കുടുംബാംഗം')
                      .toString();
                  final senderPhoto = getSafePhotoUrl(
                    data['sender_photo'] ??
                    data['author_photo'] ??
                    data['creator_photo'] ??
                    data['creator_photo_url'] ??
                    data['author_avatar'],
                  );
                  final tharavadu = (data['sender_tharavadu'] ??
                          data['tharavadu_name'] ??
                          data['clan_name'] ??
                          data['tharavadu'])
                      ?.toString();
                  final likesList = (data['likes'] is List)
                      ? List<String>.from(data['likes'])
                      : <String>[];

                  DateTime createdAt = now;
                  if (data['created_at_timestamp'] is Timestamp) {
                    createdAt = (data['created_at_timestamp'] as Timestamp).toDate();
                  } else if (data['created_at'] != null) {
                    createdAt = DateTime.tryParse(data['created_at'].toString()) ?? now;
                  }

                  livePosts.add(
                    StatusPost(
                      id: doc.id,
                      creatorId: (data['user_id'] ?? data['author_id'] ?? 'user').toString(),
                      clanId: (data['clan_id'] as num?)?.toInt() ?? 1,
                      content: text,
                      feedPhotoUrl: isVideo ? null : mediaUrl,
                      imageBytes: postBytes,
                      videoUrl: isVideo ? mediaUrl : null,
                      postType: mediaUrl != null && mediaUrl.isNotEmpty
                          ? (isVideo ? PostType.video : PostType.photo)
                          : PostType.text,
                      createdAt: createdAt,
                      creatorName: senderName,
                      creatorPhotoUrl: senderPhoto,
                      creatorTharavadu: tharavadu,
                      likes: likesList,
                      reactions: const {},
                    ),
                  );
                } catch (e) {
                  debugPrint('Error parsing post document ${doc.id}: $e');
                }
              }

              final displayPosts = livePosts;

              if (displayPosts.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.photo_library_outlined, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      const Text(
                        'പോസ്റ്റുകളോ ഫോട്ടോകളോ ലഭ്യമല്ല',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'No posts or photos found.',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                itemCount: displayPosts.length,
                padding: const EdgeInsets.only(bottom: 90, top: 10),
                itemBuilder: (context, index) {
                  return buildStatusPostItem(displayPosts[index]);
                },
              );
            },
          ),

          // താഴെ വലതുവശത്തുള്ള 'സ്റ്റാറ്റസ് ആഡ് ചെയ്യാനുള്ള' ഫ്ലോട്ടിംഗ് ബട്ടൺ
          Positioned(
            bottom: 20,
            right: 20,
            child: FloatingActionButton.extended(
              backgroundColor: const Color(0xFFD4AF37),
              onPressed: () => onAddStatusPressed(context),
              icon: const Icon(Icons.add_a_photo, color: Color(0xFF0F1E36)),
              label: const Text(
                "സ്റ്റാറ്റസ് വെക്കുക",
                style: TextStyle(color: Color(0xFF0F1E36), fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
