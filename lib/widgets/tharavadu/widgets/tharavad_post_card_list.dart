import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/photo_helper.dart';
import '../../../core/widgets/watermarked_image.dart';
import '../../../core/widgets/fullscreen_image_viewer.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/kurichiyar_logic_engine.dart';
import '../../../core/services/compatibility_filter_service.dart';
import '../../../core/services/matching_service.dart';
import '../../../core/services/tharavadu_likes_sync_service.dart';
import '../../../core/services/notification_manager.dart';
import '../../../core/services/tharavadu_presence_service.dart';
import '../../../features/clan_feed/tharavadu_list.dart';
import '../../../features/clan_feed/audio_player_widget.dart';
import '../tharavadu_profile_card_item.dart';
import '../in_chat_poll.dart';
import '../in_chat_post.dart';
import '../../../features/clan_feed/clan_feed_post_card.dart';
import '../../../core/services/tharavadu_feed_service.dart';
import '../../../core/models/tharavadu_election_model.dart';
import '../../../core/services/tharavadu_election_service.dart';
import 'tharavadu_election_card.dart';

class TharavadPostCardList extends StatefulWidget {
  final Clan clan;
  final UserProfile? currentUser;
  final Function(String effectiveImageUrl)? onClanImageUpdate;

  const TharavadPostCardList({
    super.key,
    required this.clan,
    this.currentUser,
    this.onClanImageUpdate,
  });

  @override
  State<TharavadPostCardList> createState() => _TharavadPostCardListState();
}

class _TharavadPostCardListState extends State<TharavadPostCardList> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ScrollController _scrollController = ScrollController();

  List<Map<String, dynamic>> _chatMessages = [];
  int _lastMessagesCount = 0;
  bool? _isClanMember;
  String? _currentWinningIconPostId;

  bool get _isTharavaduAdmin {
    final u = widget.currentUser ?? MockData().currentUser;
    if (u == null) return false;
    if (u.isAdmin) return true;
    final r = u.role.toLowerCase().trim();
    return r == 'admin' ||
        r == 'super_admin' ||
        r == 'clan_admin' ||
        r == 'tharavad_admin' ||
        r == 'elder' ||
        r == 'mooppan';
  }

  @override
  void initState() {
    super.initState();
    final initialUser = widget.currentUser ?? MockData().currentUser;
    _isClanMember = _computeIsMember(initialUser);

    if (widget.currentUser != null) {
      CompatibilityFilterService.instance.init(widget.currentUser!);
    }
    _checkInitialMembership();
    _runMatrimonyDebug();
    _initStreams();

    // Register presence (Online status)
    final myName = initialUser?.name.isNotEmpty == true ? initialUser!.name : 'അംഗം';
    TharavaduPresenceService.instance.setPresence(
      clanId: widget.clan.id,
      userId: _getCurrentUserId(),
      userName: myName,
      userPhoto: initialUser?.photoUrl,
      isOnline: true,
    );

    // 7-day TTL auto-deletion check
    TharavaduFeedService.instance.purgeExpiredPosts();
  }

  Stream<List<Map<String, dynamic>>>? _messagesStream;
  Stream<List<Map<String, dynamic>>>? _profilesStream;
  Stream<List<TharavaduMemberPresence>>? _presenceStream;
  Stream<TharavaduElection?>? _electionStream;

  void _initStreams() {
    _messagesStream = getTharavadMessagesStream(widget.clan.name, clanId: widget.clan.id);
    _profilesStream = getMatchingProfilesStream();
    _presenceStream = TharavaduPresenceService.instance.getPresenceStream(widget.clan.id);
    _electionStream = TharavaduElectionService.instance.streamActiveOrLatestElection(widget.clan.id);
  }

  @override
  void didUpdateWidget(covariant TharavadPostCardList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clan.name != widget.clan.name || oldWidget.clan.id != widget.clan.id) {
      _initStreams();
    }
  }

  @override
  void dispose() {
    // Clear presence (Offline status)
    final u = widget.currentUser ?? MockData().currentUser;
    final myName = u?.name.isNotEmpty == true ? u!.name : 'അംഗം';
    TharavaduPresenceService.instance.setPresence(
      clanId: widget.clan.id,
      userId: _getCurrentUserId(),
      userName: myName,
      userPhoto: u?.photoUrl,
      isOnline: false,
      isTyping: false,
    );
    _scrollController.dispose();
    super.dispose();
  }

  String _getCurrentUserId() {
    return FirebaseAuth.instance.currentUser?.uid ??
        widget.currentUser?.id ??
        MockData().currentUser?.id ??
        'user_1';
  }

  Future<void> _checkInitialMembership() async {
    if (widget.clan.id == 9999) {
      if (mounted) setState(() => _isClanMember = true);
      return;
    }

    final u = widget.currentUser ?? MockData().currentUser;
    if (u != null && u.id != 'guest') {
      final isMember = _computeIsMember(u);
      if (isMember) {
        if (mounted) setState(() => _isClanMember = true);
      }
    }
  }

  Future<void> _runMatrimonyDebug() async {
    try {
      final String activeTharavadName = widget.clan.name;
      final String currentMoiety = KurichiyarLogicEngine.getMoiety(
        activeTharavadName,
      );
      final String targetMoiety = (currentMoiety.toUpperCase().contains('PAN'))
          ? 'BANDHU'
          : 'PANTHI';
      final String currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

      debugPrint('--- MATRIMONY DEBUG START ---');
      debugPrint(
        'Active Clan: $activeTharavadName | Moiety: $currentMoiety | Target:$targetMoiety',
      );
      debugPrint('Logged-in User ID: $currentUserId');

      final response = await _firestore.collection('kurichiyar_profiles').get();
      debugPrint('Total Raw Profiles in DB: ${response.docs.length}');

      for (var doc in response.docs) {
        final p = doc.data();
        final pId = doc.id;
        final pName = p['name'] ?? p['full_name'] ?? p['displayName'] ?? p['fullName'] ?? 'അംഗം';
        final pMoiety =
            (p['moiety'] ??
                    KurichiyarLogicEngine.getMoiety(
                      p['mother_tharavadu'] ?? '',
                    ))
                .toString()
                .trim()
                .toUpperCase();
        final isSelf = pId == currentUserId;
        final isPanthi = pMoiety.contains('PAN') || pMoiety.contains('പന്തി');
        final targetIsPanthi = targetMoiety.toUpperCase().contains('PAN');
        final matchesTarget = targetIsPanthi ? isPanthi : !isPanthi;

        debugPrint(
          'Profile: $pName | ID: $pId | Moiety:$pMoiety | IsSelf: $isSelf | TargetMatch:$matchesTarget',
        );
      }
      debugPrint('--- MATRIMONY DEBUG END ---');
    } catch (e) {
      debugPrint('MATRIMONY DEBUG ERROR: $e');
    }
  }

  DateTime _parseDateTime(dynamic val) {
    if (val is Timestamp) return val.toDate();
    if (val is DateTime) return val;
    if (val is String && val.isNotEmpty) {
      return DateTime.tryParse(val) ?? DateTime.now();
    }
    return DateTime.now();
  }

  Stream<List<Map<String, dynamic>>> getTharavadMessagesStream(
    String tharavadName, {
    int? clanId,
  }) {
    Query<Map<String, dynamic>> query = _firestore.collection('tharavad_chat_messages');
    final targetClanId = clanId ?? widget.clan.id;

    if (targetClanId > 0 && targetClanId != 9999) {
      query = query.where('clan_id', isEqualTo: targetClanId);
    } else if (tharavadName.isNotEmpty) {
      query = query.where('tharavad_name', isEqualTo: tharavadName);
    }

    return query.snapshots().map((snap) {
      final list = snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
      list.sort((a, b) {
        final tA = _parseDateTime(a['created_at'] ?? a['timestamp']);
        final tB = _parseDateTime(b['created_at'] ?? b['timestamp']);
        return tA.compareTo(tB);
      });
      return list;
    });
  }

  Stream<List<Map<String, dynamic>>> getMatchingProfilesStream() {
    final String currentMoiety = KurichiyarLogicEngine.getMoiety(
      widget.clan.name,
    );
    final bool targetIsPanthi = !currentMoiety.toUpperCase().contains('PAN');

    return _firestore
        .collection('kurichiyar_profiles')
        .snapshots()
        .map((snap) {
      final list = snap.docs.map((d) => {'id': d.id, ...d.data()}).where((p) {
        final rawMoiety = (p['moiety'] ??
                KurichiyarLogicEngine.getMoiety(
                  p['mother_tharavadu'] ?? '',
                ))
            .toString()
            .trim()
            .toUpperCase();
        final isPanthi =
            rawMoiety.contains('PAN') || rawMoiety.contains('പന്തി');
        return targetIsPanthi ? isPanthi : !isPanthi;
      }).toList();

      list.sort((a, b) {
        final tA = _parseDateTime(a['created_at'] ?? a['timestamp']);
        final tB = _parseDateTime(b['created_at'] ?? b['timestamp']);
        return tB.compareTo(tA);
      });

      return list;
    });
  }

  Map<String, dynamic>? _mapTharavadMessage(Map<String, dynamic> row) {
    // 7-day TTL auto-deletion filter (Rule 3)
    final now = DateTime.now();
    final expStr = row['expires_at']?.toString();
    if (expStr != null && expStr.isNotEmpty) {
      final expDt = DateTime.tryParse(expStr);
      if (expDt != null && now.isAfter(expDt)) return null;
    } else {
      final rawCreated = row['created_at'] ?? row['timestamp'];
      DateTime? crDt;
      if (rawCreated is Timestamp) {
        crDt = rawCreated.toDate();
      } else if (rawCreated is DateTime) {
        crDt = rawCreated;
      } else if (rawCreated != null) {
        crDt = DateTime.tryParse(rawCreated.toString());
      }
      if (crDt != null && now.difference(crDt).inDays >= 7) return null;
    }

    final myId = _getCurrentUserId();
    final authUid = FirebaseAuth.instance.currentUser?.uid;
    final userProfileId = widget.currentUser?.id;
    final mockId = MockData().currentUser?.id;
    final senderId = row['sender_id']?.toString() ?? '';

    final bool isMe = (senderId.isNotEmpty &&
        (senderId == myId ||
            (authUid != null && senderId == authUid) ||
            (userProfileId != null && senderId == userProfileId) ||
            (mockId != null && senderId == mockId)));

    final String msgType = row['message_type'] ?? 'TEXT';
    final String content = (row['content'] ?? row['message'] ?? '').toString();

    final rawDate = row['created_at'] ?? row['timestamp'];
    final DateTime msgDate = _parseDateTime(rawDate);

    return {
      'id': row['id']?.toString() ?? '',
      'sender_name': row['sender_name'] ?? 'അംഗം',
      'sender_photo': row['sender_photo'] ?? '',
      'sender_id': senderId.isNotEmpty ? senderId : 'user_1',
      'text': msgType == 'TEXT' ? content : '',
      'media_url': msgType != 'TEXT' ? (row['media_url'] ?? content) : '',
      'message_type': msgType,
      'is_video': row['is_video'] == true || msgType == 'VIDEO',
      'is_profile_card':
          row['is_profile_card'] == true || row['is_profile_card'] == 'true',
      'is_profile_card_empty':
          row['is_profile_card_empty'] == true ||
          row['is_profile_card_empty'] == 'true',
      'is_me': isMe,
      'likes': row['likes_count'] ?? 0,
      'liked_by': <String>{},
      'member_liked_by': <String>{},
      'comments': <String>[],
      'status': row['status'] ?? 'SENT',
      'audience_scope': row['audience_scope'] ?? 'THARAVAD_ONLY',
      'is_pinned': row['is_pinned'] == true,
      'pinned_by': row['pinned_by'] ?? '',
      'timestamp': msgDate,
      'time': DateFormat('hh:mm a').format(msgDate),
    };
  }

  Widget _buildStatusTicks(String? status) {
    final s = (status ?? 'SENT').toUpperCase();
    if (s == 'READ') {
      return const Icon(Icons.done_all, size: 14, color: Colors.green);
    } else if (s == 'DELIVERED') {
      return const Icon(Icons.done_all, size: 14, color: Colors.amber);
    } else {
      return const Icon(Icons.check, size: 14, color: Colors.red);
    }
  }

  bool _computeIsMember(UserProfile? u) {
    if (widget.clan.id == 9999) return true;
    if (u == null || u.id == 'guest' || u.id.isEmpty) return false;
    if (u.isAdmin) return true;

    final String myMotherClan = (u.motherTharavadu ?? u.mothersTarawad ?? '')
        .toString()
        .toLowerCase()
        .trim();
    final String activeClan = widget.clan.name.toLowerCase().trim();

    final bool isClanMember =
        myMotherClan.isNotEmpty &&
        (activeClan.contains(myMotherClan) ||
            myMotherClan.contains(activeClan));

    if (isClanMember) return true;

    final targetClanId = widget.clan.id;
    final targetClanIdStr = targetClanId.toString();

    if (targetClanId != 0) {
      if (u.tharavaduId == targetClanId ||
          u.motherClanId == targetClanId ||
          u.fatherClanId == targetClanId ||
          (u.ownIllamId != null && u.ownIllamId == targetClanId) ||
          (u.motherIllamId != null && u.motherIllamId == targetClanId) ||
          (u.fatherIllamId != null && u.fatherIllamId == targetClanId) ||
          u.tharavaduId.toString() == targetClanIdStr ||
          u.motherClanId.toString() == targetClanIdStr ||
          u.fatherClanId.toString() == targetClanIdStr) {
        return true;
      }
    }

    final cName = widget.clan.name.trim().toLowerCase();
    final cNameMl = widget.clan.nameMl.trim().toLowerCase();
    final cNameEn = widget.clan.nameEn.trim().toLowerCase();

    final userTharavaduNames = <String>[
      u.tharavaduName.trim().toLowerCase(),
      (u.motherTharavadu ?? '').trim().toLowerCase(),
      (u.mothersTarawad ?? '').trim().toLowerCase(),
      (u.fatherTharavadu ?? '').trim().toLowerCase(),
    ];

    for (final name in userTharavaduNames) {
      if (name.isNotEmpty &&
          (name == cName ||
              name == cNameMl ||
              name == cNameEn ||
              cName.contains(name) ||
              cNameMl.contains(name) ||
              cNameEn.contains(name) ||
              name.contains(cName) ||
              name.contains(cNameMl) ||
              name.contains(cNameEn))) {
        return true;
      }
    }

    final cleanClanEn = _normalizeTharavaduText(widget.clan.name);
    final cleanClanMl = _normalizeTharavaduText(widget.clan.nameMl);

    final normalizedUserNames = userTharavaduNames
        .map((n) => _normalizeTharavaduText(n))
        .where((n) => n.isNotEmpty)
        .toList();

    for (final uName in normalizedUserNames) {
      if (cleanClanEn.isNotEmpty &&
          (cleanClanEn.contains(uName) || uName.contains(cleanClanEn))) {
        return true;
      }
      if (cleanClanMl.isNotEmpty &&
          (cleanClanMl.contains(uName) || uName.contains(cleanClanMl))) {
        return true;
      }
    }

    return false;
  }

  String _normalizeTharavaduText(String? str) {
    if (str == null) return '';
    return str
        .toLowerCase()
        .replaceAll(RegExp(r'[\(\)\[\]\{\}\-\_\,\.\:\;\/\\\|]'), ' ')
        .replaceAll('panthi', '')
        .replaceAll('bandhu', '')
        .replaceAll('പന്തി', '')
        .replaceAll('ബന്ധു', '')
        .replaceAll('തറവാട്', '')
        .replaceAll('tharavadu', '')
        .replaceAll('tharavad', '')
        .replaceAll('ഗ്രൂപ്പ്', '')
        .replaceAll('group', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  bool _canViewMessage(Map<String, dynamic> row) {
    final bool isMember =
        _isClanMember ??
        _computeIsMember(widget.currentUser ?? MockData().currentUser);

    final myId = _getCurrentUserId();
    final authUid = FirebaseAuth.instance.currentUser?.uid;
    final userProfileId = widget.currentUser?.id;
    final mockId = MockData().currentUser?.id;
    final senderId = row['sender_id']?.toString() ?? '';

    final bool isOwn = (senderId.isNotEmpty &&
        (senderId == myId ||
            (authUid != null && senderId == authUid) ||
            (userProfileId != null && senderId == userProfileId) ||
            (mockId != null && senderId == mockId)));

    if (isOwn) return true;

    // Strict Rule 1: Messages and posts must be visible to members belonging to that specific Tharavadu
    if (widget.clan.id == 9999 || isMember) return true;

    // Fallback: If message belongs to this clan ID, let member view
    final clanId = row['clan_id'];
    if (clanId != null &&
        (clanId == widget.clan.id ||
            clanId.toString() == widget.clan.id.toString())) {
      return true;
    }

    final thName =
        (row['tharavad_name'] ?? '').toString().trim().toLowerCase();
    final activeClan = widget.clan.name.trim().toLowerCase();
    if (thName.isNotEmpty &&
        (thName == activeClan ||
            activeClan.contains(thName) ||
            thName.contains(activeClan))) {
      return true;
    }

    return false;
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 200), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _scrollToBottomIfNeeded(int currentCount) {
    if (currentCount > _lastMessagesCount) {
      _lastMessagesCount = currentCount;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    }
  }

  Future<void> _toggleLikeInDB(String postId, bool isLiked) async {
    final userId = _getCurrentUserId();
    if (postId.startsWith('msg_')) return;

    final docId = '${postId}_$userId';
    if (isLiked) {
      try {
        await _firestore.collection('post_likes').doc(docId).set({
          'post_id': postId,
          'user_id': userId,
          'created_at': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('Error inserting like in DB: $e');
      }
    } else {
      try {
        await _firestore.collection('post_likes').doc(docId).delete();
      } catch (e) {
        debugPrint('Error deleting like in DB: $e');
      }
    }

    _checkAndUpdateTharavadProfilePhoto();
    TharavaduLikesSyncService.syncClanTotalLikes(widget.clan.id);
  }

  void _checkAndUpdateTharavadProfilePhoto() {
    String? topPhotoUrl;
    String? topPostId;
    String? topAuthorId;
    int maxLikes = 0;
    DateTime? earliestCreatedAt;

    final candidatePhotos = _chatMessages.where((msg) {
      final mediaUrl = msg['media_url'] as String?;
      final isVideo = msg['is_video'] == true;
      final isAudio =
          msg['message_type'] == 'AUDIO' ||
          (mediaUrl != null &&
              (mediaUrl.endsWith('.m4a') || mediaUrl.endsWith('.mp3')));
      return mediaUrl != null && mediaUrl.isNotEmpty && !isVideo && !isAudio;
    }).toList();

    for (final msg in candidatePhotos) {
      final int likes =
          msg['likes'] as int? ??
          (msg['liked_by'] as Set<String>?)?.length ??
          0;
      final ts = msg['timestamp'] is DateTime
          ? msg['timestamp'] as DateTime
          : DateTime.tryParse(msg['created_at']?.toString() ?? '') ??
                DateTime.now();

      if (likes > maxLikes ||
          (likes == maxLikes &&
              maxLikes > 0 &&
              earliestCreatedAt != null &&
              ts.isBefore(earliestCreatedAt))) {
        maxLikes = likes;
        topPhotoUrl = msg['media_url'] as String;
        topPostId = msg['id']?.toString();
        topAuthorId =
            msg['user_id']?.toString() ?? msg['author_id']?.toString();
        earliestCreatedAt = ts;
      }
    }

    final effectiveImageUrl = (topPhotoUrl != null && topPhotoUrl.isNotEmpty)
        ? topPhotoUrl
        : (widget.clan.imageUrl ?? '');

    if (topPostId != _currentWinningIconPostId) {
      _currentWinningIconPostId = topPostId;
      if (effectiveImageUrl.isNotEmpty) {
        widget.onClanImageUpdate?.call(effectiveImageUrl);
        MockData().submitClanPhoto(
          widget.clan.id,
          effectiveImageUrl,
          isProfilePhoto: true,
        );

        try {
          _firestore
              .collection('kurichiyar_clans')
              .doc(widget.clan.id.toString())
              .set({
                'image_url': effectiveImageUrl,
                'profile_image_url': effectiveImageUrl,
                'icon_url': effectiveImageUrl,
                'icon_post_id': topPostId,
              }, SetOptions(merge: true));
        } catch (_) {}

        TharavaduService.instance.syncClans();
      }

      if (topAuthorId != null && topAuthorId.isNotEmpty && maxLikes > 0) {
        NotificationManager.showNotification(
          title: '🎉 തറവാട് ഐക്കൺ അപ്‌ഡേറ്റ്!',
          body:
              'അഭിനന്ദനങ്ങൾ! നിങ്ങളുടെ ഫോട്ടോ ${widget.clan.name} തറവാടിന്റെ ഔദ്യോഗിക പ്രൊഫൈൽ ചിത്രമായി മാറി ($maxLikes ലൈക്കുകൾ)!',
        );
      }
    }
  }

  bool _validateLikingPermission(Map<String, dynamic> msg) {
    final user = widget.currentUser ?? MockData().currentUser;
    final bool isLoggedIn =
        user != null && user.id != 'guest' && user.id.isNotEmpty;
    if (!isLoggedIn && FirebaseAuth.instance.currentUser == null) {
      _showGuestAuthPrompt();
      return false;
    }

    final bool isMember = _isClanMember ?? _computeIsMember(user);
    final rawVisibility =
        (msg['visibility']?.toString() ??
                msg['privacy_level']?.toString() ??
                'public')
            .toLowerCase()
            .trim();

    String visibility = 'public';
    if (rawVisibility == 'members_only' || rawVisibility == 'tharavadu_only') {
      visibility = 'members_only';
    } else if (rawVisibility == 'guest_only' ||
        rawVisibility == 'guest_allowed') {
      visibility = 'guest_only';
    } else {
      visibility = 'public';
    }

    if (visibility == 'members_only') {
      if (!isMember && widget.clan.id != 9999) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'സ്വന്തം തറവാട്ടുകാർക്ക് മാത്രമേ ലൈക്ക് ചെയ്യാനാകൂ (Members Only).',
            ),
            backgroundColor: Color(0xFF000080),
          ),
        );
        return false;
      }
    } else if (visibility == 'guest_only') {
      if (isMember && widget.clan.id != 9999) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ഗെസ്റ്റ് സന്ദർശകർക്ക് മാത്രമേ ലൈക്ക് ചെയ്യാനാകൂ (Guest Only).',
            ),
            backgroundColor: Color(0xFFE65100),
          ),
        );
        return false;
      }
    }

    return true;
  }

  void _openFullScreenImage(BuildContext context, String imageUrl) {
    final safeUrl = getSafePhotoUrl(imageUrl);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullscreenImageViewer(
          imageUrls: [safeUrl.isNotEmpty ? safeUrl : imageUrl],
          initialIndex: 0,
        ),
      ),
    );
  }

  void _showGuestAuthPrompt() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 28,
                backgroundColor: Color(0xFF000080),
                child: Icon(Icons.lock_person, size: 28, color: Colors.amber),
              ),
              const SizedBox(height: 16),
              const Text(
                'സന്ദേശമയക്കാൻ ലോഗിൻ ചെയ്യുക',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF000080),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'തറവാട് സന്ദേശങ്ങൾ അയക്കാനും ഫോട്ടോകളും വീഡിയോകളും പങ്കുവെക്കാനും ദയവായി രജിസ്റ്റർ ചെയ്യുക അല്ലെങ്കിൽ ലോഗിൻ ചെയ്യുക.',
                style: TextStyle(fontSize: 13, color: Colors.black87),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: Color(0xFF000080)),
                      ),
                      child: const Text(
                        'Login',
                        style: TextStyle(
                          color: Color(0xFF000080),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF000080),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text(
                        'Register',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _showChatMessageComments(
    BuildContext context,
    Map<String, dynamic> msg,
  ) {
    final commentController = TextEditingController();
    final comments = (msg['comments'] as List<String>?) ?? <String>[];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            top: 16,
            left: 16,
            right: 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'അഭിപ്രായങ്ങൾ (Comments)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              if (comments.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'അഭിപ്രായങ്ങൾ ഒന്നും ലഭ്യമല്ല.',
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 200),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: comments.length,
                    itemBuilder: (context, index) {
                      return ListTile(
                        title: Text(
                          comments[index],
                          style: const TextStyle(fontSize: 13),
                        ),
                      );
                    },
                  ),
                ),
              const Divider(),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: commentController,
                      decoration: const InputDecoration(
                        hintText: 'അഭിപ്രായം രേഖപ്പെടുത്തുക...',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.send, color: Color(0xFF000080)),
                    onPressed: () async {
                      final text = commentController.text.trim();
                      if (text.isNotEmpty) {
                        setState(() {
                          comments.add(text);
                          msg['comments'] = comments;
                        });
                        commentController.clear();
                        Navigator.pop(ctx);

                        final postId = msg['id'];
                        final userId =
                            FirebaseAuth.instance.currentUser?.uid ??
                            widget.currentUser?.id;
                        if (postId != null && userId != null) {
                          try {
                            await _firestore.collection('post_comments').add({
                              'post_id': postId,
                              'user_id': userId,
                              'comment': text,
                              'created_at': FieldValue.serverTimestamp(),
                            });
                          } catch (_) {}
                        }
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmAndDeletePost(
    Map<String, dynamic> msg, {
    bool isAdminAction = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              isAdminAction ? Icons.shield : Icons.delete_forever,
              color: Colors.red,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isAdminAction
                    ? 'അനുചിതമായ സന്ദേശം ഒഴിവാക്കുക'
                    : 'മെസ്സേജ് ഡിലീറ്റ് ചെയ്യുക',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(
          isAdminAction
              ? 'തറവാട് അഡ്മിൻ എന്ന നിലയിൽ ഈ അനുചിതമായ സന്ദേശം ഗ്രൂപ്പിൽ നിന്ന് ഡിലീറ്റ് ചെയ്യണോ? (Delete inappropriate message as Tharavadu Admin?)'
              : 'ഈ മെസ്സേജ് ഡിലീറ്റ് ചെയ്യണോ? (Delete this message?)',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'റദ്ദാക്കുക',
              style: TextStyle(color: Colors.grey),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'ഡിലീറ്റ് ചെയ്യുക',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final postId = msg['id']?.toString();
      if (postId != null) {
        try {
          await _firestore
              .collection('tharavad_chat_messages')
              .doc(postId)
              .delete();
        } catch (e) {
          debugPrint('Error deleting tharavad message: $e');
        }

        _checkAndUpdateTharavadProfilePhoto();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isAdminAction
                    ? '🛡️ തറവാട് അഡ്മിൻ ഈ സന്ദേശം ഒഴിവാക്കി (Removed by Admin).'
                    : 'മെസ്സേജ് വിജയകരമായി ഡിലീറ്റ് ചെയ്തു.',
              ),
              backgroundColor: const Color(0xFF000080),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    }
  }

  Future<void> _togglePinAnnouncement(Map<String, dynamic> msg) async {
    final postId = msg['id']?.toString();
    if (postId == null || postId.isEmpty) return;
    final bool currentPinned = msg['is_pinned'] == true;
    final newPinned = !currentPinned;

    try {
      final user = widget.currentUser ?? MockData().currentUser;
      final currentUserName =
          user?.name.isNotEmpty == true ? user!.name : 'തറവാട് അഡ്മിൻ';

      await _firestore.collection('tharavad_chat_messages').doc(postId).update({
        'is_pinned': newPinned,
        'pinned_at': newPinned ? FieldValue.serverTimestamp() : null,
        'pinned_by': newPinned ? currentUserName : null,
      });

      setState(() {
        msg['is_pinned'] = newPinned;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newPinned
                  ? '📌 സന്ദേശം തറവാട് അറിയിപ്പായി പിൻ ചെയ്തു (Pinned as Announcement).'
                  : 'സന്ദേശത്തിന്റെ പിൻ ഒഴിവാക്കി (Unpinned).',
            ),
            backgroundColor: const Color(0xFF000080),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error toggling pin announcement: $e');
    }
  }

  Widget _buildVisibilityBadge(String? rawVis) {
    final raw = (rawVis ?? 'public').toLowerCase().trim();
    String vis = 'public';
    if (raw == 'members_only' || raw == 'tharavadu_only') {
      vis = 'members_only';
    } else if (raw == 'guest_only' || raw == 'guest_allowed') {
      vis = 'guest_only';
    } else {
      vis = 'public';
    }

    IconData icon;
    String label;
    Color color;
    Color bgColor;

    if (vis == 'members_only') {
      icon = Icons.lock_outline;
      label = 'തറവാട്ടുകാർക്ക് മാത്രം';
      color = const Color(0xFF000080);
      bgColor = const Color(0xFFE8EAF6);
    } else if (vis == 'guest_only') {
      icon = Icons.remove_red_eye_outlined;
      label = 'ഗെസ്റ്റ് മോഡ്';
      color = const Color(0xFFE65100);
      bgColor = const Color(0xFFFFF3E0);
    } else {
      icon = Icons.public_outlined;
      label = 'എല്ലാവർക്കും കാണാം';
      color = const Color(0xFF2E7D32);
      bgColor = const Color(0xFFE8F5E9);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatBubble(Map<String, dynamic> msg, bool isMe, bool canPost) {
    final type = msg['message_type'] ?? 'TEXT';
    final hasMedia =
        msg['media_url'] != null && msg['media_url'].toString().isNotEmpty;
    final isAudio = type == 'AUDIO';
    final authUid = FirebaseAuth.instance.currentUser?.uid;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.85,
        ),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isMe ? const Color(0xFFDCF8C6) : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: isMe ? const Radius.circular(12) : Radius.zero,
            bottomRight: isMe ? Radius.zero : const Radius.circular(12),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (msg['is_pinned'] == true) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.amber.shade600),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.push_pin, size: 12, color: Color(0xFFB8860B)),
                    const SizedBox(width: 4),
                    Text(
                      '📌 തറവാട് അറിയിപ്പ് (Announcement)${msg['pinned_by'] != null && msg['pinned_by'].toString().isNotEmpty ? ' • ${msg['pinned_by']}' : ''}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF5C3E00),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (!isMe)
                  Text(
                    msg['sender_name'] ?? 'അംഗം',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Color(0xFF000080),
                    ),
                  )
                else
                  const SizedBox.shrink(),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isTharavaduAdmin) ...[
                      GestureDetector(
                        onTap: () => _togglePinAnnouncement(msg),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          margin: const EdgeInsets.only(right: 6),
                          child: Tooltip(
                            message: msg['is_pinned'] == true
                                ? 'പിൻ ഒഴിവാക്കുക (Unpin)'
                                : 'അറിയിപ്പായി പിൻ ചെയ്യുക (Pin Announcement)',
                            child: Icon(
                              msg['is_pinned'] == true
                                  ? Icons.push_pin
                                  : Icons.push_pin_outlined,
                              size: 15,
                              color: msg['is_pinned'] == true
                                  ? const Color(0xFFB8860B)
                                  : Colors.grey.shade600,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (isMe ||
                        (authUid != null &&
                            (msg['user_id'] == authUid ||
                                msg['author_id'] == authUid)) ||
                        _isTharavaduAdmin)
                      GestureDetector(
                        onTap: () => _confirmAndDeletePost(
                          msg,
                          isAdminAction: !isMe && _isTharavaduAdmin,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          child: Tooltip(
                            message: !isMe && _isTharavaduAdmin
                                ? 'അഡ്മിൻ: അനുചിതമായ സന്ദേശം ഒഴിവാക്കുക (Delete Inappropriate Message)'
                                : 'ഡിലീറ്റ് ചെയ്യുക',
                            child: Icon(
                              !isMe && _isTharavaduAdmin
                                  ? Icons.shield_outlined
                                  : Icons.delete_outline,
                              size: 15,
                              color: !isMe && _isTharavaduAdmin
                                  ? Colors.deepOrange
                                  : Colors.redAccent,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            if (hasMedia) ...[
              const SizedBox(height: 6),
              if (msg['is_tharavadu_tag'] == true) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade100,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.amber.shade500),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.star,
                        size: 12,
                        color: Color(0xFFB8860B),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '🏛️ തറവാട് ഐക്കൺ നോമിനേഷൻ (${msg['likes'] ?? 0} ലൈക്കുകൾ)',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF5C3E00),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: msg['is_video'] == true
                    ? GestureDetector(
                        onTap: () {
                          final vUrl = msg['media_url']?.toString() ?? '';
                          if (vUrl.isNotEmpty) {
                            showDialog(
                              context: context,
                              builder: (_) => VideoPlayerDialog(videoUrl: vUrl),
                            );
                          }
                        },
                        child: Container(
                          height: 180,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              if (msg['media_url'].toString().startsWith('http'))
                                Image.network(
                                  msg['media_url'],
                                  height: 180,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const SizedBox(),
                                ),
                              Container(color: Colors.black45),
                              const Icon(
                                Icons.play_circle_fill,
                                color: Colors.white,
                                size: 54,
                              ),
                              Positioned(
                                bottom: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.videocam,
                                        color: Colors.amberAccent,
                                        size: 12,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'വീഡിയോ (30s Max)',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : GestureDetector(
                        onTap: () => _openFullScreenImage(
                          context,
                          msg['media_url'].toString(),
                        ),
                        child: Image.network(
                          msg['media_url'].toString(),
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, err, stack) =>
                              const SizedBox(),
                        ),
                      ),
              ),
            ],
            if (isAudio && msg['media_url'] != null) ...[
              const SizedBox(height: 6),
              AudioPlayerWidget(
                audioUrl: msg['media_url'].toString(),
                accentColor: const Color(0xFF000080),
              ),
            ] else if (msg['message_type'] == 'POLL')
              InChatPollWidget(
                msg: msg,
                isClanMember: canPost,
                onVote: (idx) {
                  if (!canPost) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'നിങ്ങളുടെ സ്വന്തം തറവാട്ടിൽ മാത്രമേ വോട്ട് ചെയ്യാൻ അനുവാദമുള്ളൂ.',
                        ),
                        backgroundColor: Color(0xFF000080),
                      ),
                    );
                    return;
                  }
                  final userVotedOptionIndex = msg['user_voted_index'] as int?;
                  final options = (msg['poll_options'] as List<dynamic>);
                  final opt = options[idx] as Map<String, dynamic>;
                  setState(() {
                    if (userVotedOptionIndex == null) {
                      opt['votes'] = (opt['votes'] as int) + 1;
                      msg['user_voted_index'] = idx;
                    } else if (userVotedOptionIndex != idx) {
                      final prevOpt =
                          options[userVotedOptionIndex] as Map<String, dynamic>;
                      prevOpt['votes'] = ((prevOpt['votes'] as int) - 1).clamp(
                        0,
                        9999,
                      );
                      opt['votes'] = (opt['votes'] as int) + 1;
                      msg['user_voted_index'] = idx;
                    }
                  });
                },
              )
            else if (msg['message_type'] == 'POST' ||
                msg['message_type'] == 'ANNOUNCEMENT')
              InChatPostWidget(msg: msg)
            else if (msg['text'].toString().isNotEmpty && !isAudio) ...[
              const SizedBox(height: 4),
              Text(
                msg['text'],
                style: const TextStyle(fontSize: 14, color: Colors.black87),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        if (!_validateLikingPermission(msg)) {
                          return;
                        }
                        final myId = _getCurrentUserId();
                        final likedBy =
                            (msg['liked_by'] as Set<String>?) ?? <String>{};
                        final bool wasLiked = likedBy.contains(myId);
                        setState(() {
                          if (wasLiked) {
                            likedBy.remove(myId);
                            msg['likes'] = ((msg['likes'] as int? ?? 1) - 1)
                                .clamp(0, 9999);
                          } else {
                            likedBy.add(myId);
                            msg['likes'] = (msg['likes'] as int? ?? 0) + 1;
                          }
                          msg['liked_by'] = likedBy;
                        });
                        _toggleLikeInDB(msg['id'].toString(), !wasLiked);
                      },
                      child: Row(
                        children: [
                          Icon(
                            ((msg['liked_by'] as Set<String>?)?.contains(
                                      _getCurrentUserId(),
                                    ) ??
                                    false)
                                ? Icons.favorite
                                : Icons.favorite_border,
                            size: 16,
                            color:
                                ((msg['liked_by'] as Set<String>?)?.contains(
                                      _getCurrentUserId(),
                                    ) ??
                                    false)
                                ? Colors.red
                                : Colors.grey.shade600,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${msg['likes'] ?? 0}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    GestureDetector(
                      onTap: () {
                        if (!canPost) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'നിങ്ങളുടെ സ്വന്തം തറവാട്ടിലെ പോസ്റ്റുകളിൽ മാത്രമേ നിങ്ങൾക്ക് പ്രതികരിക്കാനാകൂ (Members Only).',
                              ),
                              backgroundColor: Color(0xFF000080),
                            ),
                          );
                          return;
                        }
                        _showChatMessageComments(context, msg);
                      },
                      child: Row(
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 15,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${(msg['comments'] as List<dynamic>?)?.length ?? 0}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildVisibilityBadge(
                      msg['visibility']?.toString() ??
                          msg['privacy_level']?.toString(),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      msg['time'] ?? '',
                      style: TextStyle(
                        fontSize: 9.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 4),
                      _buildStatusTicks(msg['status']?.toString()),
                    ],
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _getWelcomeMessages() {
    final displayName = widget.clan.nameMl.isNotEmpty
        ? widget.clan.nameMl
        : widget.clan.name;
    final welcomeId = 'welcome_${widget.clan.id}';
    final welcomeDate = DateTime.now().subtract(const Duration(days: 2));

    return [
      {
        'id': welcomeId,
        'sender_name': 'സിസ്റ്റം',
        'sender_photo': '',
        'text':
            '🏛️ സ്വാഗതം! ഇത് നിങ്ങളുടെ ഔദ്യോഗിക $displayName തറവാട് കൂട്ടായ്മയാണ്.',
        'media_url': '',
        'message_type': 'ANNOUNCEMENT',
        'likes': 0,
        'liked_by': <String>{},
        'member_liked_by': <String>{},
        'comments': <String>[],
        'is_me': false,
        'timestamp': welcomeDate,
        'time': DateFormat('hh:mm a').format(welcomeDate),
      },
    ];
  }

  @override
  Widget build(BuildContext context) {
    final bool isMember =
        _isClanMember ??
        _computeIsMember(widget.currentUser ?? MockData().currentUser);
    final bool canPost = (isMember || widget.clan.id == 9999);

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _messagesStream,
      builder: (context, chatSnapshot) {
        if (chatSnapshot.hasError) {
          debugPrint('Tharavad chat stream error: ${chatSnapshot.error}');
        }
        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: _profilesStream,
          builder: (context, profilesSnapshot) {
            if (chatSnapshot.connectionState == ConnectionState.waiting &&
                chatSnapshot.data == null) {
              return const Center(
                child: CircularProgressIndicator(color: Color(0xFF000080)),
              );
            }

            final List<Map<String, dynamic>> dbMessages = [];
            for (final row in (chatSnapshot.data ?? [])) {
              final mapped = _mapTharavadMessage(row);
              if (mapped != null) {
                dbMessages.add(mapped);
              }
            }

            final List<Map<String, dynamic>> dbWelcomeMessages = [];
            dbWelcomeMessages.addAll(_getWelcomeMessages());
            dbWelcomeMessages.addAll(dbMessages);

            final rawProfiles = profilesSnapshot.data ?? [];
            final String activeClan = widget.clan.name.trim().toLowerCase();
            final String activeClanMl = widget.clan.nameMl.trim().toLowerCase();
            final String currentUserId = _getCurrentUserId();

            final eligibleMatches = rawProfiles.where((profile) {
              final pId = profile['id'] ?? '';
              final pMotherClan = (profile['mother_tharavadu'] ?? profile['mother_clan'] ?? profile['primary_tharavadu'] ?? '')
                  .toString()
                  .trim()
                  .toLowerCase();
              final pFatherClan = (profile['father_tharavadu'] ?? profile['father_clan'] ?? '')
                  .toString()
                  .trim()
                  .toLowerCase();
              final pMotherClanId = (profile['mother_clan_id'] as num?)?.toInt() ?? 0;
              final pFatherClanId = (profile['father_clan_id'] as num?)?.toInt() ?? 0;

              // Rule 1: DO NOT show a member inside their own Tharavadu group!
              if (pMotherClanId == widget.clan.id ||
                  pFatherClanId == widget.clan.id ||
                  pMotherClan == activeClan ||
                  pMotherClan == activeClanMl ||
                  pFatherClan == activeClan ||
                  pFatherClan == activeClanMl) {
                return false;
              }

              // Rule 2: Check clan-moiety marriage compatibility!
              final candProfile = UserProfile.fromMap(profile);
              final me = widget.currentUser ?? MockData().currentUser;
              if (me != null) {
                return MatchingService.isMatchEligible(me, candProfile);
              }
              return true;
            }).toList();

            final List<Map<String, dynamic>> cardMessages = [];
            final String feedMoiety = KurichiyarLogicEngine.getMoiety(
              widget.clan.name,
            );
            final String oppositeMoiety =
                (feedMoiety.toUpperCase().contains('PAN'))
                ? 'BANDHU'
                : 'PANTHI';

            if (eligibleMatches.isEmpty) {
              final emptyMsgId = 'card_matrimony_empty_${widget.clan.id}';
              cardMessages.add({
                'id': emptyMsgId,
                'sender_name': 'സിസ്റ്റം',
                'sender_photo': '',
                'text':
                    '$oppositeMoiety വംശത്തിലുള്ള പുതിയ പ്രൊഫൈലുകൾ ഉടൻ ലഭ്യമാകും',
                'media_url': '',
                'message_type': 'PROFILE_CARD_EMPTY',
                'is_profile_card_empty': true,
                'likes': 0,
                'liked_by': <String>{},
                'member_liked_by': <String>{},
                'comments': <String>[],
                'is_me': false,
                'timestamp': DateTime.now().subtract(
                  const Duration(minutes: 5),
                ),
                'time': DateFormat(
                  'hh:mm a',
                ).format(DateTime.now().subtract(const Duration(minutes: 5))),
              });
            } else {
              for (final cand in eligibleMatches.take(2)) {
                final cardMsgId = 'card_matrimony_${cand['id']}';
                final String candName = cand['full_name'] ??
                    cand['name'] ??
                    cand['displayName'] ??
                    cand['fullName'] ??
                    'അംഗം';
                final String candPhoto = cand['photo_url'] ??
                    cand['photoUrl'] ??
                    cand['image_url'] ??
                    cand['imageUrl'] ??
                    '';
                cardMessages.add({
                  'id': cardMsgId,
                  'sender_name': candName,
                  'sender_photo': candPhoto,
                  'text': 'അനുയോജ്യമായ പുതിയ ആലോചന (Compatible Match)',
                  'media_url': candPhoto,
                  'message_type': 'PROFILE_CARD',
                  'is_profile_card': true,
                  'shared_profile_id': cand['id'],
                  'age': cand['age'] ?? 25,
                  'father_clan': cand['father_tharavadu'] ?? 'Kurichiyar',
                  'mother_clan': cand['mother_tharavadu'] ?? 'Kurichiyar',
                  'likes': 0,
                  'liked_by': <String>{},
                  'member_liked_by': <String>{},
                  'comments': <String>[],
                  'is_me': false,
                  'timestamp': DateTime.now().subtract(
                    const Duration(minutes: 5),
                  ),
                  'time': DateFormat(
                    'hh:mm a',
                  ).format(DateTime.now().subtract(const Duration(minutes: 5))),
                });
              }
            }

            final List<Map<String, dynamic>> combined = List.from(
              dbWelcomeMessages,
            );
            combined.addAll(cardMessages);

            _chatMessages = combined;

            final List<Map<String, dynamic>> displayMessages = combined
                .where(_canViewMessage)
                .toList();

            // Smart Dynamic Sorting (Rule 2): Highest likes appear first; if tied, chronological order!
            displayMessages.sort((a, b) {
              final likesA = (a['likes'] as int?) ?? 0;
              final likesB = (b['likes'] as int?) ?? 0;
              if (likesB != likesA && (likesA > 0 || likesB > 0)) {
                return likesB.compareTo(likesA);
              }
              final tsA = a['timestamp'] is DateTime
                  ? a['timestamp'] as DateTime
                  : _parseDateTime(a['created_at'] ?? a['timestamp']);
              final tsB = b['timestamp'] is DateTime
                  ? b['timestamp'] as DateTime
                  : _parseDateTime(b['created_at'] ?? b['timestamp']);
              return tsA.compareTo(tsB);
            });

            _scrollToBottomIfNeeded(displayMessages.length);

            Map<String, dynamic>? pinnedMsg;
            for (final m in displayMessages) {
              if (m['is_pinned'] == true) {
                pinnedMsg = m;
                break;
              }
            }

            return StreamBuilder<List<TharavaduMemberPresence>>(
              stream: _presenceStream,
              builder: (context, presenceSnapshot) {
                final presenceList = presenceSnapshot.data ?? [];
                final onlineMembers = presenceList.where((p) => p.isOnline).toList();
                final myId = _getCurrentUserId();
                final typingMembers = presenceList.where((p) => p.isTyping && p.userId != myId).toList();

                return Column(
                  children: [
                    if (pinnedMsg != null)
                      _buildPinnedAnnouncementBanner(pinnedMsg, _isTharavaduAdmin),
                    if (onlineMembers.isNotEmpty)
                      _buildOnlinePresenceBar(onlineMembers),
                    StreamBuilder<TharavaduElection?>(
                      stream: _electionStream,
                      builder: (context, electionSnap) {
                        final election = electionSnap.data;
                        if (election == null) {
                          if (_isTharavaduAdmin) {
                            return Container(
                              margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () async {
                                  await TharavaduElectionService.instance.seedElectionForClan(
                                    clanId: widget.clan.id,
                                    clanName: widget.clan.name,
                                  );
                                },
                                icon: const Icon(Icons.how_to_vote, size: 14, color: Color(0xFF000080)),
                                label: Builder(
                                  builder: (ctx) {
                                    final isMl = Localizations.localeOf(ctx).languageCode.toLowerCase() == 'ml';
                                    return Text(
                                      isMl ? 'തറവാട് അഡ്മിൻ തെരഞ്ഞെടുപ്പ് ആരംഭിക്കുക' : 'Start Election',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF000080),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        }
                        return TharavaduElectionCard(
                          election: election,
                          isClanMember: _isClanMember == true,
                          currentUser: widget.currentUser,
                        );
                      },
                    ),
                    Expanded(
                      child: displayMessages.isEmpty
                          ? const Center(child: Text('സന്ദേശങ്ങൾ ഒന്നുമില്ല.'))
                          : ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                              itemCount: displayMessages.length,
                              itemBuilder: (context, index) {
                                final msg = displayMessages[index];
                                final isMe = msg['sender_id'] == _getCurrentUserId();
                                final isProfileCard = msg['is_profile_card'] == true;
                                final isProfileCardEmpty = msg['is_profile_card_empty'] == true;

                                if (isProfileCardEmpty) {
                                  return Card(
                                    margin: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 4,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    color: const Color(0xFFFFF9E6),
                                    child: Padding(
                                      padding: const EdgeInsets.all(16.0),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.info_outline, color: Colors.orange),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Builder(
                                              builder: (context) {
                                                final String feedMoietyVal =
                                                    KurichiyarLogicEngine.getMoiety(
                                                      widget.clan.name,
                                                    );
                                                final String oppositeMoietyVal =
                                                    (feedMoietyVal.toUpperCase().contains(
                                                      'PAN',
                                                    ))
                                                    ? 'BANDHU'
                                                    : 'PANTHI';
                                                return Text(
                                                  '$oppositeMoietyVal വംശത്തിലുള്ള പുതിയ പ്രൊഫൈലുകൾ ഉടൻ ലഭ്യമാകും',
                                                  style: const TextStyle(
                                                    color: Colors.orange,
                                                    fontSize: 13,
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

                                if (isProfileCard) {
                                  return TharavaduProfileCardItem(
                                    msg: msg,
                                    isClanMember: canPost,
                                    currentUserId: _getCurrentUserId(),
                                    clan: widget.clan,
                                    onLikeToggle: (postId, isLiked) {
                                      final myId = _getCurrentUserId();
                                      final likedBy =
                                          (msg['liked_by'] as Set<String>?) ?? <String>{};
                                      setState(() {
                                        if (isLiked) {
                                          likedBy.add(myId);
                                          msg['likes'] = (msg['likes'] as int? ?? 0) + 1;
                                        } else {
                                          likedBy.remove(myId);
                                          msg['likes'] = ((msg['likes'] as int? ?? 1) - 1)
                                              .clamp(0, 9999);
                                        }
                                        msg['liked_by'] = likedBy;
                                      });
                                      _toggleLikeInDB(postId, isLiked);
                                    },
                                    onCommentTap: (m) => _showChatMessageComments(context, m),
                                  );
                                }

                                return _buildChatBubble(msg, isMe, canPost);
                              },
                            ),
                    ),
                    if (typingMembers.isNotEmpty)
                      _buildTypingIndicator(typingMembers),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildPinnedAnnouncementBanner(
    Map<String, dynamic> pinnedMsg,
    bool isAdmin,
  ) {
    final text = pinnedMsg['text']?.toString() ?? '';
    final sender = pinnedMsg['sender_name'] ?? 'അഡ്മിൻ';
    final hasMedia = (pinnedMsg['media_url'] ?? '').toString().isNotEmpty;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF59E0B)),
        boxShadow: [
          BoxShadow(
            color: Colors.amber.withValues(alpha: 0.15),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.amber.shade200,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.push_pin, size: 16, color: Color(0xFF92400E)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Text(
                      '📌 തറവാട് ഔദ്യോഗിക അറിയിപ്പ്',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF92400E),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '• $sender',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  text.isNotEmpty
                      ? text
                      : (hasMedia ? '📷 ഫോട്ടോ / മീഡിയ സന്ദേശം' : ''),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF1E293B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (isAdmin) ...[
            TextButton(
              onPressed: () => _togglePinAnnouncement(pinnedMsg),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(40, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Unpin',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFB45309),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOnlinePresenceBar(List<TharavaduMemberPresence> onlineMembers) {
    final count = onlineMembers.length;
    final names = onlineMembers.take(3).map((m) => m.userName).join(', ');
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF10B981).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF10B981).withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: Color(0xFF10B981),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count അംഗങ്ങൾ ഓൺലൈനിലുണ്ട് ($names${count > 3 ? '...' : ''})',
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF065F46),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator(List<TharavaduMemberPresence> typingMembers) {
    final names = typingMembers.map((m) => m.userName).join(', ');
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
          border: Border.all(color: Colors.blue.shade100),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.edit, size: 12, color: Color(0xFF000080)),
            const SizedBox(width: 6),
            Text(
              '$names ടൈപ്പ് ചെയ്യുന്നു...',
              style: const TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: Color(0xFF000080),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            const _BouncingDots(),
          ],
        ),
      ),
    );
  }
}

class _BouncingDots extends StatefulWidget {
  const _BouncingDots();

  @override
  State<_BouncingDots> createState() => _BouncingDotsState();
}

class _BouncingDotsState extends State<_BouncingDots>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final delay = index * 0.2;
            final progress = (_controller.value - delay).clamp(0.0, 1.0);
            final scale = (progress < 0.5 ? progress * 2 : (1.0 - progress) * 2)
                .clamp(0.4, 1.0);
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              width: 4 * scale,
              height: 4 * scale,
              decoration: const BoxDecoration(
                color: Color(0xFF000080),
                shape: BoxShape.circle,
              ),
            );
          }),
        );
      },
    );
  }
}
