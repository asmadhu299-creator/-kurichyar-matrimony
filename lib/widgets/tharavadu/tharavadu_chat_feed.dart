import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import 'widgets/tharavad_feed_header.dart';
import 'widgets/tharavad_post_card_list.dart';
import 'widgets/tharavad_chat_input_bar.dart';

class TharavaduChatFeed extends StatelessWidget {
  final Clan clan;
  final UserProfile? currentUser;
  final VoidCallback? onUploadSuccess;
  final Function(String imageUrl) onClanImageUpdate;

  const TharavaduChatFeed({
    super.key,
    required this.clan,
    this.currentUser,
    this.onUploadSuccess,
    required this.onClanImageUpdate,
  });

  bool _computeIsClanMember(UserProfile? me) {
    if (clan.id == 9999) return true;
    if (me == null || me.id == 'guest' || me.id.isEmpty) return false;
    if (me.isAdmin) return true;

    final targetClanId = clan.id;
    if (targetClanId != 0) {
      if (me.tharavaduId == targetClanId ||
          me.motherClanId == targetClanId ||
          me.fatherClanId == targetClanId ||
          me.ownIllamId == targetClanId ||
          me.motherIllamId == targetClanId) {
        return true;
      }
    }

    final cName = clan.name.trim().toLowerCase();
    final cNameMl = clan.nameMl.trim().toLowerCase();
    final cNameEn = clan.nameEn.trim().toLowerCase();

    final userTharavaduNames = <String>[
      me.tharavaduName.trim().toLowerCase(),
      (me.motherTharavadu ?? '').trim().toLowerCase(),
      (me.mothersTarawad ?? '').trim().toLowerCase(),
      (me.fatherTharavadu ?? '').trim().toLowerCase(),
    ];

    for (final name in userTharavaduNames) {
      if (name.isNotEmpty &&
          (name == cName ||
              name == cNameMl ||
              name == cNameEn ||
              cName.contains(name) ||
              cNameMl.contains(name) ||
              name.contains(cName) ||
              name.contains(cNameMl))) {
        return true;
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final me = currentUser ?? MockData().currentUser;
    final bool isClanMember = _computeIsClanMember(me);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          TharavadFeedHeader(canPost: isClanMember),
          Expanded(
            child: isClanMember
                ? TharavadPostCardList(
                    clan: clan,
                    currentUser: currentUser,
                    onClanImageUpdate: onClanImageUpdate,
                  )
                : _buildRestrictedNotice(context),
          ),
        ],
      ),
      bottomNavigationBar: isClanMember
          ? TharavadChatInputBar(clan: clan, currentUser: currentUser)
          : null,
    );
  }

  Widget _buildRestrictedNotice(BuildContext context) {
    final clanTitle = clan.nameMl.isNotEmpty ? clan.nameMl : clan.name;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF000080).withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.lock_person_rounded,
                size: 52,
                color: Color(0xFF000080),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              '$clanTitle തറവാട് ചാറ്റ് & ഫീഡ്',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.shield_outlined, size: 14, color: Color(0xFF854D0E)),
                  SizedBox(width: 6),
                  Text(
                    'അംഗങ്ങൾക്ക് മാത്രം പ്രവേശനം (Members Only)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF854D0E),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'ഈ തറവാട്ടിലെ കുടുംബാംഗങ്ങൾക്ക് മാത്രമേ ഇവിടുത്തെ സന്ദേശങ്ങളും പോസ്റ്റുകളും കാണാനും പങ്കുവെക്കാനും അനുവാദമുള്ളൂ.\n(Messages and posts are strictly restricted to members belonging to this specific Tharavadu)',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.grey.shade600,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
