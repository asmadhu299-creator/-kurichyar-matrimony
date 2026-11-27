import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/widgets/animated_gradient_avatar_ring.dart';
import '../../../core/services/tharavadu_stories_service.dart';
import '../../tharavadu_status/ui/widgets/create_tharavadu_status_sheet.dart';
import '../../chat/tharavad_community_chat_screen.dart';
import '../tharavadu_list.dart';
import '../tharavadu_details_page.dart';
import 'tharavadu_story_full_screen_viewer.dart';

class TharavadHorizontalCircles extends StatefulWidget {
  final UserProfile? currentUser;
  final String? currentUserMotherTharavad;

  const TharavadHorizontalCircles({
    super.key,
    this.currentUser,
    this.currentUserMotherTharavad,
  });

  @override
  State<TharavadHorizontalCircles> createState() => _TharavadHorizontalCirclesState();
}

class _TharavadHorizontalCirclesState extends State<TharavadHorizontalCircles> {
  @override
  void initState() {
    super.initState();
    TharavaduStoriesService.instance.fetchActiveStories(currentUser: widget.currentUser);
  }

  void _onClanTap(BuildContext context, Clan clan, bool hasStories, UserProfile me, bool isMyTharavad) {
    if (hasStories) {
      final groups = TharavaduStoriesService.instance.cachedGroups;
      int initialIndex = groups.indexWhere((g) => g.clanId == clan.id);
      if (initialIndex == -1) {
        final clanStories = TharavaduStoriesService.instance.getStoriesForClan(clan.id);
        final group = TharavaduStoryGroup(
          clanId: clan.id,
          clan: clan,
          stories: clanStories,
          hasUnviewed: !TharavaduStoriesService.instance.isGroupAllViewed(clanStories),
        );
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TharavaduStoryFullScreenViewer(
              storyGroups: [group, ...groups.where((g) => g.clanId != clan.id)],
              initialGroupIndex: 0,
            ),
          ),
        );
        return;
      }
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TharavaduStoryFullScreenViewer(
            storyGroups: groups,
            initialGroupIndex: initialIndex,
          ),
        ),
      );
    } else if (isMyTharavad) {
      CreateTharavaduStatusSheet.show(context, preselectedClan: clan);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TharavaduDetailsPage(clan: clan, currentUser: me),
        ),
      );
    }
  }

  void _openTharavaduChat(String tharavaduId) {
    Clan? targetClan;
    final intId = int.tryParse(tharavaduId);
    if (intId != null && intId > 0) {
      targetClan = allClans.where((c) => c.id == intId).firstOrNull;
    }
    if (targetClan == null) {
      final clean = tharavaduId.trim().toLowerCase();
      targetClan = allClans.where((c) {
        return c.name.toLowerCase().contains(clean) ||
            c.nameMl.toLowerCase().contains(clean) ||
            c.nameEn.toLowerCase().contains(clean);
      }).firstOrNull;
    }

    final me = widget.currentUser ?? MockData().currentUser;

    if (targetClan != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TharavaduDetailsPage(clan: targetClan!, currentUser: me),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TharavadCommunityChatScreen(
            tharavadId: tharavaduId,
            tharavadName: me?.motherTharavadu ?? 'തറവാട്',
            moiety: 'PANTHI',
          ),
        ),
      );
    }
  }

  void _openMessageComposer() {
    final me = widget.currentUser ?? MockData().currentUser;
    final tharavaduName = me?.motherTharavadu ?? me?.motherTharavadName ?? 'തറവാട്';
    final tharavaduId = me?.motherClanId.toString() ?? 'my_tharavadu';
    final TextEditingController messageController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.chat_bubble_outline, color: Colors.blueAccent, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$tharavaduName തറവാട്ടിലേക്ക് മെസ്സേജ് അയക്കുക',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Color(0xFF000080),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: messageController,
                  maxLines: 3,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'നിങ്ങളുടെ സന്ദേശം ഇവിടെ എഴുതുക...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('റദ്ദാക്കുക'),
                    ),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final text = messageController.text.trim();
                        if (text.isEmpty) return;
                        Navigator.pop(ctx);

                        try {
                          final senderName = me?.name.isNotEmpty == true ? me!.name : 'അംഗം';
                          final senderId = me?.id ?? 'guest';

                          await FirebaseFirestore.instance
                              .collection('tharavadu_chats')
                              .doc(tharavaduId)
                              .collection('messages')
                              .add({
                            'message': text,
                            'sender_id': senderId,
                            'sender_name': senderName,
                            'timestamp': FieldValue.serverTimestamp(),
                          });

                          await FirebaseFirestore.instance
                              .collection('tharavadu_posts')
                              .add({
                            'clan_id': me?.motherClanId ?? 0,
                            'text': text,
                            'message': text,
                            'author_id': senderId,
                            'author_name': senderName,
                            'visibility': 'members_only',
                            'created_at': FieldValue.serverTimestamp(),
                          });

                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('✅ തറവാട്ടിലേക്ക് മെസ്സേജ് വിജയകരമായി അയച്ചു!'),
                                backgroundColor: Colors.green,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        } catch (e) {
                          debugPrint('Error sending message: $e');
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('സന്ദേശം അയക്കുന്നതിൽ പിശക്: $e'),
                                backgroundColor: Colors.red,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.send, size: 16, color: Colors.white),
                      label: const Text('അയക്കുക', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([MockData(), TharavaduStoriesService.instance]),
      builder: (context, child) {
        final me =
            widget.currentUser ??
            MockData().currentUser ??
            UserProfile(
              id: FirebaseAuth.instance.currentUser?.uid ?? 'guest_user',
              email:
                  FirebaseAuth.instance.currentUser?.email ??
                  'user@kurichiyarmatrimony.in',
              name: 'അംഗം',
              photoUrl: '',
              gender: Gender.male,
              maritalStatus: MaritalStatus.first,
              fatherClanId: 0,
              motherClanId: 0,
              isOutOfCaste: false,
              age: 25,
            );

        String rawClan = (widget.currentUserMotherTharavad != null && widget.currentUserMotherTharavad!.trim().isNotEmpty)
            ? widget.currentUserMotherTharavad!.trim()
            : (me.motherTharavadu ?? me.motherTharavadName ?? '').toString().trim();

        // Remove any unintended appending of the house name so exact database tharavad value is displayed cleanly
        final hName = me.houseName?.trim();
        if (hName != null && hName.isNotEmpty && rawClan.toLowerCase().contains(hName.toLowerCase())) {
          rawClan = rawClan
              .replaceAll(RegExp(r'\b' + RegExp.escape(hName) + r'\b', caseSensitive: false), '')
              .replaceAll(RegExp(r'[\(\)]'), '')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
        }

        final String myClan = rawClan;

        // Get list of active clans sorted alphabetically
        final activeClans = allClans.where((c) => c.isActive).toList();
        activeClans.sort(
          (a, b) => (a.nameMl.isNotEmpty ? a.nameMl : a.name).compareTo(
            b.nameMl.isNotEmpty ? b.nameMl : b.name,
          ),
        );

        final List<Clan> displayClans = List<Clan>.from(activeClans);
        int myIndex = -1;

        if (myClan.isNotEmpty) {
          final myClanLower = myClan.toLowerCase();
          myIndex = displayClans.indexWhere((c) {
            final cName = c.name.trim().toLowerCase();
            final cNameMl = c.nameMl.trim().toLowerCase();
            final cNameEn = c.nameEn.trim().toLowerCase();
            return myClanLower == cName ||
                myClanLower == cNameMl ||
                myClanLower == cNameEn ||
                myClanLower.contains(cName) ||
                (cName.isNotEmpty && cName.contains(myClanLower)) ||
                (cNameMl.isNotEmpty && (myClanLower.contains(cNameMl) || cNameMl.contains(myClanLower)));
          });
        }

        if (myIndex == -1 && me.motherClanId > 0) {
          myIndex = displayClans.indexWhere((c) => c.id == me.motherClanId);
        }

        if (myIndex != -1) {
          final myCircleItem = displayClans.removeAt(myIndex);
          displayClans.insert(0, myCircleItem);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Row(
                children: [
                  const Icon(Icons.diversity_3, size: 16, color: Color(0xFF000080)),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'തറവാട് ചാറ്റുകൾ (Tharavad Chats):',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Color(0xFF5C3E00),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => CreateTharavaduStatusSheet.show(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF000080).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF000080).withValues(alpha: 0.2)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add_circle, size: 13, color: Color(0xFF000080)),
                          SizedBox(width: 4),
                          Text(
                            '+ സ്റ്റാറ്റസ്',
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF000080)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 120,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: displayClans.length,
                itemBuilder: (context, index) {
                  final clan = displayClans[index];
                  final displayName = clan.displayName;
                  final hasImage = clan.imageUrl != null && clan.imageUrl!.isNotEmpty;

                  final bool isMyTharavad =
                      (me.motherClanId > 0 && clan.id == me.motherClanId) ||
                      (myClan.isNotEmpty &&
                          (myClan.contains(clan.name.trim().toLowerCase()) ||
                              clan.name.trim().toLowerCase().contains(myClan) ||
                              myClan.contains(clan.nameMl.trim().toLowerCase()) ||
                              clan.nameMl.trim().toLowerCase().contains(myClan)));

                  final clanStories = TharavaduStoriesService.instance.getStoriesForClan(clan.id);
                  final bool hasActiveStories = clanStories.isNotEmpty;
                  final bool hasUnviewed = hasActiveStories && !TharavaduStoriesService.instance.isGroupAllViewed(clanStories);

                  if (index == 0 && isMyTharavad) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 14.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              // നിലവിലുള്ള സ്റ്റോറി / തറവാട് ഐക്കൺ
                              GestureDetector(
                                onTap: () {
                                  // തറവാട് ചാറ്റ് / ഫീഡ് തുറക്കാനുള്ള ഫങ്ഷൻ
                                  _openTharavaduChat(clan.id.toString());
                                },
                                child: const CircleAvatar(
                                  radius: 28,
                                  backgroundColor: Colors.green,
                                  child: Icon(Icons.home, color: Colors.white),
                                ),
                              ),
                              const SizedBox(width: 8),

                              // പുതിയതായി ചേർക്കുന്ന 'മെസ്സേജ് അയക്കുക' (Send Message) ബട്ടൺ
                              ElevatedButton.icon(
                                onPressed: () {
                                  // സ്വന്തം തറവാട്ടിലേക്ക് മെസ്സേജ് അയക്കാനുള്ള സ്ക്രീൻ അല്ലെങ്കിൽ ഡയലോഗ് തുറക്കാൻ
                                  _openMessageComposer();
                                },
                                icon: const Icon(Icons.chat_bubble_outline, size: 16, color: Colors.white),
                                label: const Text('മെസ്സേജ് അയക്കുക', style: TextStyle(color: Colors.white, fontSize: 12)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blueAccent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            width: 140,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  displayName,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green.shade900,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.shade100,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: Colors.deepOrange.shade300,
                                      width: 0.8,
                                    ),
                                  ),
                                  child: const Text(
                                    'എന്റെ തറവാട്',
                                    style: TextStyle(
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.deepOrange,
                                    ),
                                    maxLines: 1,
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

                  return GestureDetector(
                    onTap: () => _onClanTap(context, clan, hasActiveStories, me, isMyTharavad),
                    onLongPress: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => TharavaduDetailsPage(clan: clan, currentUser: me),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12.0),
                      child: Column(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: hasActiveStories
                                        ? (hasUnviewed ? const Color(0xFF1E3A8A) : Colors.grey.shade400)
                                        : (isMyTharavad ? Colors.green : Colors.blueGrey.shade200),
                                    width: hasActiveStories ? 2.5 : (isMyTharavad ? 2.5 : 1.2),
                                  ),
                                ),
                                child: AnimatedGradientAvatarRing(
                                  isMyStatus: isMyTharavad,
                                  hasActiveStatus: hasActiveStories,
                                  paletteIndex: clan.id % AvatarRingPalettes.allPalettes.length,
                                  radius: isMyTharavad ? 28 : 26,
                                  borderWidth: hasActiveStories ? (hasUnviewed ? 2.5 : 1.5) : (isMyTharavad ? 2 : 1.2),
                                  child: CircleAvatar(
                                    radius: 24,
                                    backgroundColor: isMyTharavad
                                        ? Colors.green.shade50
                                        : Colors.brown.shade50,
                                    backgroundImage: hasImage
                                        ? NetworkImage(clan.imageUrl!)
                                        : null,
                                    child: !hasImage
                                        ? Text(
                                            displayName.isNotEmpty
                                                ? displayName[0]
                                                : 'T',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: isMyTharavad
                                                  ? Colors.green.shade900
                                                  : Colors.brown.shade800,
                                              fontSize: 15,
                                            ),
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                              if (isMyTharavad)
                                Positioned(
                                  bottom: -2,
                                  right: -2,
                                  child: GestureDetector(
                                    onTap: () => CreateTharavaduStatusSheet.show(context, preselectedClan: clan),
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF22C55E),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 2),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.2),
                                            blurRadius: 3,
                                            offset: const Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.add,
                                        color: Colors.white,
                                        size: 13,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            width: isMyTharavad ? 78 : 70,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  displayName,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: isMyTharavad
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                    color: isMyTharavad
                                        ? Colors.green.shade900
                                        : Colors.black87,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (isMyTharavad) ...[
                                  const SizedBox(height: 2),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: Colors.deepOrange.shade300,
                                        width: 0.8,
                                      ),
                                    ),
                                    child: const Text(
                                      'എന്റെ തറവാട്',
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.deepOrange,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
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
        );
      },
    );
  }
}

