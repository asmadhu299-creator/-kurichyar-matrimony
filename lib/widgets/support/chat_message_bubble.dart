import 'package:flutter/material.dart';
import '../../core/widgets/chat_status_ticks.dart';
import '../../core/widgets/person_profile_avatar.dart';
import 'chat_message_media.dart';
import 'tharavadu_cards_deck_widget.dart';
import '../../core/services/support_contact_service.dart';

/// Professional, ticketing-grade chat message bubble widget.
/// Supports sender distinction (User vs Admin vs Bot), badges, timestamps, read ticks, and date dividers.
class ChatMessageBubble extends StatelessWidget {
  final Map<String, dynamic> message;
  final bool isMe;
  final String senderTitle;
  final String? userAvatarUrl;
  final bool showDateDivider;
  final String? dateDividerText;
  final VoidCallback? onSpeakTap;
  final VoidCallback? onLiveAdminCallTap;
  final Function(String reply)? onSuggestedReplyTap;
  final VoidCallback? onOpenLineageCheckerTap;
  final Function(String profileId)? onOpenProfileDetailTap;
  final Function(String tharavaduName)? onSelectTharavadu;

  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.isMe,
    required this.senderTitle,
    this.userAvatarUrl,
    this.showDateDivider = false,
    this.dateDividerText,
    this.onSpeakTap,
    this.onLiveAdminCallTap,
    this.onSuggestedReplyTap,
    this.onOpenLineageCheckerTap,
    this.onOpenProfileDetailTap,
    this.onSelectTharavadu,
  });

  @override
  Widget build(BuildContext context) {
    final text = message['message']?.toString() ?? '';
    final createdAt = message['created_at'] != null
        ? DateTime.tryParse(message['created_at'].toString())?.toLocal()
        : null;

    final timeStr = createdAt != null
        ? '${createdAt.hour.toString().padLeft(2, '0')}:${createdAt.minute.toString().padLeft(2, '0')}'
        : '';

    final String senderType = (message['sender_type'] ?? '')
        .toString()
        .toLowerCase();
    final bool isBot = senderType == 'bot' || message['is_bot'] == true;

    Color badgeColor = Colors.amber.shade900;
    IconData badgeIcon = Icons.verified_user;
    Color avatarBg = const Color(0xFF000080);
    IconData avatarIcon = Icons.shield_outlined;
    Color avatarIconColor = Colors.amberAccent;
    String displayTitle = senderTitle.isNotEmpty ? senderTitle : 'Support Team';

    if (isBot) {
      badgeColor = Colors.teal.shade800;
      badgeIcon = Icons.smart_toy;
      avatarBg = const Color(0xFF005F73);
      avatarIcon = Icons.smart_toy;
      avatarIconColor = Colors.cyanAccent;
      displayTitle = '🤖 Support Assistant';
    }

    final suggestedReplies = (!isMe && onSuggestedReplyTap != null)
        ? _extractSuggestedReplies(text)
        : const <String>[];

    final List<dynamic> matchingProfiles = message['matching_profiles'] is List
        ? (message['matching_profiles'] as List)
        : const [];

    return Column(
      children: [
        if (showDateDivider &&
            dateDividerText != null &&
            dateDividerText!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.blueGrey.shade100.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  dateDividerText!,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.blueGrey.shade800,
                  ),
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            mainAxisAlignment: isMe
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isMe) ...[
                CircleAvatar(
                  radius: 16,
                  backgroundColor: avatarBg,
                  child: Icon(avatarIcon, size: 16, color: avatarIconColor),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isMe ? const Color(0xFF000080) : Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isMe ? 16 : 2),
                      bottomRight: Radius.circular(isMe ? 2 : 16),
                    ),
                    border: isMe
                        ? null
                        : Border.all(
                            color: isBot
                                ? Colors.teal.shade100
                                : Colors.grey.shade200,
                          ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: isMe
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isMe) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(badgeIcon, size: 12, color: badgeColor),
                            const SizedBox(width: 4),
                            Text(
                              displayTitle,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: badgeColor,
                                letterSpacing: 0.3,
                              ),
                            ),
                            if (onSpeakTap != null) ...[
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: onSpeakTap,
                                child: Icon(
                                  Icons.volume_up,
                                  size: 14,
                                  color: badgeColor.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                      ],
                      ChatMessageMedia(message: message),
                      if (text.trim().isNotEmpty)
                        Text(
                          text,
                          style: TextStyle(
                            color: isMe ? Colors.white : Colors.black87,
                            fontSize: 14,
                            height: 1.35,
                          ),
                        ),
                      if (!isMe &&
                          onLiveAdminCallTap != null &&
                          _shouldShowCallAdminButton(text)) ...[
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade700,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(
                            Icons.phone_in_talk,
                            size: 14,
                            color: Colors.white,
                          ),
                          label: const Text(
                            '📞 ലൈവ് അഡ്മിനെ വിളിക്കുക (Call Admin)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          onPressed: onLiveAdminCallTap,
                        ),
                      ],
                      if (!isMe &&
                          onOpenLineageCheckerTap != null &&
                          _shouldShowLineageCheckerButton(text)) ...[
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF005F73),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(
                            Icons.family_restroom,
                            size: 14,
                            color: Colors.cyanAccent,
                          ),
                          label: const Text(
                            '🛡️ പന്തി പൊരുത്ത പരിശോധന തുറക്കുക (Lineage Checker)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          onPressed: onOpenLineageCheckerTap,
                        ),
                      ],
                      if (!isMe &&
                          (message['show_tharavadu_cards'] == true ||
                              (message['tharavadu_cards'] is List &&
                                  (message['tharavadu_cards'] as List).isNotEmpty) ||
                              text.contains('57 തറവാടുകൾ') ||
                              text.contains('57 തറവാട്')) &&
                          onSelectTharavadu != null) ...[
                        const SizedBox(height: 8),
                        TharavaduCardsDeckWidget(
                          onSelectTharavadu: onSelectTharavadu!,
                        ),
                      ],
                      if (matchingProfiles.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: matchingProfiles.map((p) {
                            final pMap = Map<String, dynamic>.from(p as Map);
                            final pId = pMap['id']?.toString() ?? '';
                            final name = pMap['name']?.toString() ?? 'അംഗം';
                            final genderMl = pMap['gender_ml']?.toString() ?? '';
                            final age = pMap['age']?.toString() ?? '';
                            final tharavadu =
                                pMap['tharavadu']?.toString() ?? '';
                            final moiety = pMap['moiety']?.toString() ?? '';
                            final district = pMap['district']?.toString() ?? '';

                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: Colors.green.shade200),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.03),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  PersonProfileAvatar(
                                    person: pMap,
                                    radius: 22,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                name,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF1E293B),
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.green.shade100,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: const Text(
                                                '100% പൊരുത്തം',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF15803D),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '$genderMl • $age വയസ്സ് • $district',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '🛡️ $tharavadu ($moiety)',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF005F73),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF000080),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 6,
                                      ),
                                      minimumSize: const Size(60, 32),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onPressed: pId.isNotEmpty &&
                                            onOpenProfileDetailTap != null
                                        ? () => onOpenProfileDetailTap!(pId)
                                        : null,
                                    child: const Text(
                                      'കാണുക',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                      if (suggestedReplies.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: suggestedReplies.map((choice) {
                            return ActionChip(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              backgroundColor: const Color(0xFFE0F2FE),
                              side: BorderSide(color: Colors.blue.shade200),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              label: Text(
                                choice,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF000080),
                                ),
                              ),
                              onPressed: () => onSuggestedReplyTap!(choice),
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (timeStr.isNotEmpty)
                            Text(
                              timeStr,
                              style: TextStyle(
                                fontSize: 10,
                                color: isMe
                                    ? Colors.white70
                                    : Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          if (isMe) ...[
                            const SizedBox(width: 4),
                            ChatStatusTicks.fromMap(message, isMe: true),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (isMe) const SizedBox(width: 8),
              if (!isMe) const SizedBox(width: 32),
            ],
          ),
        ),
      ],
    );
  }

  bool _shouldShowCallAdminButton(String content) {
    final lower = content.toLowerCase();
    final contentDigits = content.replaceAll(RegExp(r'\D'), '');
    final activeDigits = SupportContactService.instance.current.whatsappDigits;
    final hasActivePhone = activeDigits.length >= 10 &&
        contentDigits.contains(activeDigits.substring(activeDigits.length - 10));
    return hasActivePhone ||
        lower.contains('സഹായത്തിനായി വിളിക്കുക') ||
        lower.contains('അഡ്മിനെ ബന്ധപ്പെടുക') ||
        lower.contains('ലൈവ് അഡ്മിൻ') ||
        lower.contains('talk to live admin') ||
        lower.contains('live admin') ||
        lower.contains('call admin') ||
        lower.contains('8129057934') ||
        lower.contains('8606415174');
  }

  bool _shouldShowLineageCheckerButton(String content) {
    final lower = content.toLowerCase();
    return lower.contains('പന്തി പൊരുത്ത പരിശോധന') ||
        lower.contains('lineage checker') ||
        lower.contains('moiety checker') ||
        lower.contains('പൊരുത്ത പരിശോധന തുറക്കുക');
  }

  List<String> _extractSuggestedReplies(String content) {
    if (message['suggested_replies'] is List) {
      return (message['suggested_replies'] as List)
          .map((e) => e.toString())
          .toList();
    }
    final lower = content.toLowerCase();

    // Wizard Q1: Clan Hub Joining
    if (lower.contains('കുടുംബ തറവാട് കൂട്ടായ്മയിൽ') ||
        lower.contains('family clan hub') ||
        lower.contains('താല്പര്യപ്പെടുന്നുണ്ടോ') ||
        lower.contains('[അതെ') ||
        lower.contains('[yes')) {
      return [
        '✅ അതെ, തറവാട് കൂട്ടായ്മയിൽ ചേരണം (Yes)',
        '❌ അല്ല, വ്യക്തിഗതമായി മാത്രം (No)',
      ];
    }

    // Wizard Q2: Tharavadu / Clan Lineage
    if (lower.contains('തറവാട്ടുപേര്') ||
        lower.contains('അമ്മയുടെ തറവാട്') ||
        lower.contains('maternal tharavadu') ||
        lower.contains('പന്തി പൊരുത്തം') ||
        lower.contains('lineage checker')) {
      return [
        '🛡️ പന്തി പൊരുത്ത പരിശോധന (Lineage Checker)',
        '🎂 പ്രായപരിധി & ജില്ല (Preferences)',
        '📞 ലൈവ് അഡ്മിൻ (Live Admin)',
      ];
    }

    // Wizard Q3: Matching Preferences
    if (lower.contains('മുൻഗണനകൾ') ||
        lower.contains('പങ്കാളിയെക്കുറിച്ചുള്ള') ||
        lower.contains('matching preferences') ||
        lower.contains('matching criteria')) {
      return [
        '🎂 പ്രായപരിധി (Age)',
        '🎓 വിദ്യാഭ്യാസം & ജോലി (Career)',
        '📍 ജില്ല / സ്ഥലം (Location)',
      ];
    }

    // General follow-up actions
    if (lower.contains('അടുത്ത പടി') ||
        lower.contains('സഹായിക്കാം') ||
        lower.contains('പരിശോധിക്കണമോ')) {
      return [
        '📌 പ്രൊഫൈൽ അപ്രൂവൽ നില',
        '💳 ഫോൺ നമ്പർ അൺലോക്ക് (₹49)',
        '🛡️ പന്തി പൊരുത്ത പരിശോധന',
      ];
    }

    return [];
  }
}
