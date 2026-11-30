import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/widgets/animated_gradient_avatar_ring.dart';
import '../../../core/services/tharavadu_stories_service.dart';
import '../../tharavadu_status/ui/widgets/create_tharavadu_status_sheet.dart';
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
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TharavaduDetailsPage(clan: clan, currentUser: me),
        ),
      );
    }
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


