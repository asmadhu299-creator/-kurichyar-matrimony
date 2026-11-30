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

  String _normalizeTharavad(String? str) {
    if (str == null) return '';
    return str
        .toLowerCase()
        .replaceAll(RegExp(r'[()[\]{}\-_,.:;/\\|]'), ' ')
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

    final userTharavadStr = (me.motherTharavadu ??
            me.motherTharavadName ??
            me.mothersTarawad ??
            me.tharavaduName ??
            '')
        .trim();

    final normUser = _normalizeTharavad(userTharavadStr);
    final normClanName = _normalizeTharavad(clan.name);
    final normClanMl = _normalizeTharavad(clan.nameMl);
    final normClanEn = _normalizeTharavad(clan.nameEn);

    if (normUser.isNotEmpty) {
      if (normClanName.isNotEmpty &&
          (normUser == normClanName ||
              normUser.contains(normClanName) ||
              normClanName.contains(normUser))) {
        return true;
      }
      if (normClanMl.isNotEmpty &&
          (normUser == normClanMl ||
              normUser.contains(normClanMl) ||
              normClanMl.contains(normUser))) {
        return true;
      }
      if (normClanEn.isNotEmpty &&
          (normUser == normClanEn ||
              normUser.contains(normClanEn) ||
              normClanEn.contains(normUser))) {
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
            child: TharavadPostCardList(
              clan: clan,
              currentUser: currentUser,
              onClanImageUpdate: onClanImageUpdate,
            ),
          ),
        ],
      ),
      bottomNavigationBar: isClanMember
          ? TharavadChatInputBar(clan: clan, currentUser: currentUser)
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                border: Border(top: BorderSide(color: Colors.amber.shade300)),
              ),
              child: const SafeArea(
                top: false,
                child: Row(
                  children: [
                    Icon(Icons.lock_outline, size: 18, color: Color(0xFF854D0E)),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'സ്വന്തം തറവാട്ടിൽ മാത്രമേ മെസ്സേജ് അയക്കാൻ സാധിക്കൂ (വായന മാത്രം)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF854D0E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
