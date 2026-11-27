import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import '../../core/widgets/animated_gradient_avatar_ring.dart';
import '../chat/tharavad_community_chat_screen.dart';
import 'tharavadu_list.dart';
import 'tharavadu_details_page.dart';

class ClanFeedStories extends StatelessWidget {
  final UserProfile currentUser;
  final MockData mockData;

  const ClanFeedStories({
    super.key,
    required this.currentUser,
    required this.mockData,
  });

  bool _isUserOwnClan(Clan clan, UserProfile user) {
    if (user.id == 'guest' || user.id.isEmpty) return false;

    final targetId = clan.id;
    final targetIdStr = targetId.toString();

    // 1. Direct ID comparison strictly matching Mother's Clan ID / Mother's Illam ID
    if (targetId != 0) {
      if ((user.motherClanId > 0 && user.motherClanId == targetId) ||
          (user.motherIllamId != null && user.motherIllamId == targetId) ||
          (user.motherClanId.toString() == targetIdStr)) {
        return true;
      }
      // If user.tharavaduId matches targetId and is not father's clan
      if (user.tharavaduId > 0 &&
          user.tharavaduId == targetId &&
          user.fatherClanId != targetId) {
        return true;
      }
    }

    // 2. Direct string match strictly on Mother's Tharavadu names
    final cName = clan.name.trim().toLowerCase();
    final cNameMl = clan.nameMl.trim().toLowerCase();
    final cNameEn = clan.nameEn.trim().toLowerCase();

    final motherNames = [
      (user.motherTharavadu ?? '').trim().toLowerCase(),
      (user.motherTharavadName ?? '').trim().toLowerCase(),
      (user.mothersTarawad ?? '').trim().toLowerCase(),
    ].where((s) => s.isNotEmpty).toList();

    for (final mN in motherNames) {
      for (final cN in [cName, cNameMl, cNameEn]) {
        if (cN.isEmpty) continue;
        if (mN == cN || mN.contains(cN) || cN.contains(mN)) {
          return true;
        }
      }
    }

    // 3. Normalized Text comparison on Mother's Tharavadu
    String normalize(String? str) {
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

    final cNames = [
      normalize(clan.name),
      normalize(clan.nameEn),
      normalize(clan.nameMl),
    ].where((s) => s.isNotEmpty).toList();

    for (final mN in motherNames) {
      final normMN = normalize(mN);
      if (normMN.isEmpty) continue;
      for (final cN in cNames) {
        if (normMN == cN || normMN.contains(cN) || cN.contains(normMN)) {
          return true;
        }
      }
    }

    return false;
  }

  void _openTharavaduChat(BuildContext context, String tharavaduId) {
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

    if (targetClan != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TharavaduDetailsPage(clan: targetClan!, currentUser: currentUser),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TharavadCommunityChatScreen(
            tharavadId: tharavaduId,
            tharavadName: currentUser.motherTharavadu ?? 'തറവാട്',
            moiety: 'PANTHI',
          ),
        ),
      );
    }
  }

  void _openMessageComposer(BuildContext context) {
    final tharavaduName = currentUser.motherTharavadu ?? currentUser.motherTharavadName ?? 'തറവാട്';
    final tharavaduId = currentUser.motherClanId.toString();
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
                          final senderName = currentUser.name.isNotEmpty ? currentUser.name : 'അംഗം';
                          final senderId = currentUser.id.isNotEmpty ? currentUser.id : 'guest';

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
                            'clan_id': currentUser.motherClanId,
                            'text': text,
                            'message': text,
                            'author_id': senderId,
                            'author_name': senderName,
                            'visibility': 'members_only',
                            'created_at': FieldValue.serverTimestamp(),
                          });

                          if (context.mounted) {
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
                          if (context.mounted) {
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
    // Get list of active clans sorted alphabetically
    final activeClans = allClans.where((c) => c.isActive).toList();
    activeClans.sort(
      (a, b) => (a.nameMl.isNotEmpty ? a.nameMl : a.name).compareTo(
        b.nameMl.isNotEmpty ? b.nameMl : b.name,
      ),
    );

    final String userTharavad =
        (currentUser.motherTharavadu ?? currentUser.motherTharavadName ?? '')
            .toString()
            .trim();

    // Move user's matching mother taravad to Index 0
    final List<Clan> displayClans = List<Clan>.from(activeClans);
    int myIndex = -1;
    if (userTharavad.isNotEmpty || currentUser.motherClanId > 0) {
      myIndex = displayClans.indexWhere((item) {
        final name = item.name.trim().toLowerCase();
        final nameMl = item.nameMl.trim().toLowerCase();
        final uT = userTharavad.toLowerCase();
        return _isUserOwnClan(item, currentUser) ||
            (uT.isNotEmpty &&
                (name == uT ||
                    nameMl == uT ||
                    name.contains(uT) ||
                    nameMl.contains(uT) ||
                    uT.contains(name) ||
                    uT.contains(nameMl)));
      });
    }

    if (myIndex != -1) {
      final myTaravadItem = displayClans.removeAt(myIndex);
      displayClans.insert(0, myTaravadItem);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            children: [
              Icon(Icons.diversity_3, size: 16, color: Color(0xFF000080)),
              SizedBox(width: 6),
              Text(
                'തറവാട് ചാറ്റുകൾ (Tharavad Chats):',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Color(0xFF5C3E00),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 118,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: displayClans.length,
            itemBuilder: (context, index) {
              final clan = displayClans[index];
              final displayName = clan.displayName;
              final hasImage =
                  clan.imageUrl != null && clan.imageUrl!.isNotEmpty;

              final bool isMyTharavad =
                  (userTharavad.isNotEmpty || currentUser.motherClanId > 0) &&
                  (_isUserOwnClan(clan, currentUser) ||
                      (userTharavad.isNotEmpty &&
                          (clan.name.trim().toLowerCase() ==
                                  userTharavad.toLowerCase() ||
                              clan.nameMl.trim().toLowerCase() ==
                                  userTharavad.toLowerCase() ||
                              clan.name.trim().toLowerCase().contains(
                                userTharavad.toLowerCase(),
                              ) ||
                              clan.nameMl.trim().toLowerCase().contains(
                                userTharavad.toLowerCase(),
                              ) ||
                              userTharavad.toLowerCase().contains(
                                clan.name.trim().toLowerCase(),
                              ) ||
                              userTharavad.toLowerCase().contains(
                                clan.nameMl.trim().toLowerCase(),
                              ))));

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
                              _openTharavaduChat(context, clan.id.toString());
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
                              _openMessageComposer(context);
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
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => TharavaduDetailsPage(
                        clan: clan,
                        currentUser: currentUser,
                      ),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.only(right: 12.0),
                  child: Column(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isMyTharavad
                                ? Colors.green
                                : Colors.blueGrey.shade200,
                            width: isMyTharavad ? 3.0 : 1.5,
                          ),
                        ),
                        child: AnimatedGradientAvatarRing(
                          isMyStatus: isMyTharavad,
                          hasActiveStatus: true,
                          radius: isMyTharavad ? 28 : 26,
                          borderWidth: isMyTharavad ? 2 : 1.5,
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
  }
}
