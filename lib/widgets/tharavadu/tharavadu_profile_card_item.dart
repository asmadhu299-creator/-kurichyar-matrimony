import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import '../../core/services/predictive_cache_service.dart';
import '../../features/profile_detail/profile_detail_page.dart';
import '../../core/services/kinship_service.dart';
import '../../core/services/profile_email_lookup_helper.dart';
import '../../core/utils/photo_helper.dart';
import '../../core/utils/profile_display_guard.dart';
import '../../core/widgets/kinship_compatibility_badge.dart';
import '../../core/widgets/clan_display_widget.dart';
import '../../core/services/support_contact_service.dart';

class TharavaduProfileCardItem extends StatelessWidget {
  final Map<String, dynamic> msg;
  final bool isClanMember;
  final String currentUserId;
  final Clan clan;
  final Function(String postId, bool isLiked) onLikeToggle;
  final Function(Map<String, dynamic> msg) onCommentTap;

  const TharavaduProfileCardItem({
    super.key,
    required this.msg,
    required this.isClanMember,
    required this.currentUserId,
    required this.clan,
    required this.onLikeToggle,
    required this.onCommentTap,
  });

  @override
  Widget build(BuildContext context) {
    final isMl = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml';
    final targetId = (msg['shared_profile_id'] ?? msg['profile_id'] ?? msg['user_id'] ?? msg['sender_id'] ?? msg['author_id'])?.toString().trim() ?? '';
    final targetEmail = (msg['email'] ?? msg['sender_email'] ?? msg['user_email'])?.toString().trim() ?? '';
    final cleanTargetEmail = ProfileEmailLookupHelper.normalizeEmail(targetEmail);

    final matchedProfile = MockData().profiles.firstWhere(
      (p) => (targetId.isNotEmpty && p.id == targetId) || (cleanTargetEmail.isNotEmpty && p.email == cleanTargetEmail),
      orElse: () {
        final currentMe = MockData().currentUser;
        if (currentMe != null && (currentMe.id == targetId || (cleanTargetEmail.isNotEmpty && currentMe.email == cleanTargetEmail))) {
          return currentMe;
        }
        final fallbackName = resolveValidProfileName(
          rawData: msg,
          extraCandidates: [msg['sender_name']],
        );
        return UserProfile(
          id: targetId,
          email: targetEmail,
          name: fallbackName,
          age: (msg['age'] as int?) ?? 25,
          gender: Gender.female,
          photoUrl: getSafePhotoUrl(msg),
          fatherTharavadu: clan.displayName,
          motherTharavadu: clan.displayName,
          maritalStatus: MaritalStatus.first,
          fatherClanId: clan.id,
          motherClanId: clan.id,
          isOutOfCaste: false,
        );
      },
    );
    final validName = resolveValidProfileName(
      profile: matchedProfile,
      rawData: msg,
      extraCandidates: [msg['sender_name']],
    );
    if (validName.isEmpty) return const SizedBox.shrink();
    final profile = matchedProfile;

    final String rawPhotoUrl = getSafePhotoUrl(msg);
    final String photoUrl = rawPhotoUrl.isNotEmpty ? rawPhotoUrl : getSafePhotoUrl(profile);

    final String rawFatherTharavad = (profile.fatherTharavadu != null && profile.fatherTharavadu!.isNotEmpty)
        ? profile.fatherTharavadu!
        : ((msg['father_tharavadu'] ?? msg['father_clan'])?.toString() ?? clan.displayName);

    final String rawMotherTharavad = (profile.motherTharavadu != null && profile.motherTharavadu!.isNotEmpty)
        ? profile.motherTharavadu!
        : ((msg['mother_tharavadu'] ?? msg['mother_clan'] ?? msg['taravad'] ?? msg['tharavadu'] ?? msg['mothers_tarawad'])?.toString() ?? clan.displayName);

    final String? rawMotherSub = (msg['sub_taravad'] ?? msg['sub_name'] ?? msg['sub_tharavad'] ?? profile.motherSubTharavad)?.toString().trim();

    final String motherTharavad = ClanDisplayWidget.resolveClanName(
      clanId: profile.motherClanId > 0 ? profile.motherClanId : null,
      rawName: rawMotherTharavad,
      subName: rawMotherSub,
      fallback: clan.displayName,
    );

    final String? rawFatherSub = (msg['father_sub_taravad'] ?? msg['father_sub_name'])?.toString().trim();

    final String fatherTharavad = ClanDisplayWidget.resolveClanName(
      clanId: profile.fatherClanId > 0 ? profile.fatherClanId : null,
      rawName: rawFatherTharavad,
      subName: rawFatherSub,
      fallback: clan.displayName,
    );

    final supportContact = SupportContactService.instance.current;
    final String deepLinkUrl = profile.id.isNotEmpty
        ? supportContact.buildUrl('/profile/${profile.id}')
        : supportContact.websiteUrl;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF111111), // Dark Charcoal/Black Background
        border: Border.all(
          color: Colors.amber.shade700,
          width: 3,
        ), // Rounded Golden Borders
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Golden Header Banner
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.amber.shade700,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.star, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text(
                  'kurichiyar matrimony',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Center Avatar Image with Circular Gold Ring
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.amber.shade600, width: 3),
            ),
            child: CircleAvatar(
              radius: 54,
              backgroundColor: Colors.grey.shade900,
              backgroundImage: photoUrl.isNotEmpty
                  ? NetworkImage(photoUrl)
                  : null,
              child: photoUrl.isEmpty
                  ? Icon(
                      profile.gender == Gender.male ? Icons.man : Icons.woman,
                      size: 54,
                      color: Colors.amber.shade600,
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          // Candidate Details - Real Member Name
          Builder(
            builder: (ctx) {
              final rawName = (msg['name'] ?? msg['full_name'] ?? msg['sender_name'] ?? profile.name).toString().trim();
              final displayName = (rawName.isNotEmpty && rawName != clan.displayName && rawName != clan.name)
                  ? rawName
                  : (profile.name.isNotEmpty && profile.name != clan.displayName && profile.name != clan.name ? profile.name : 'അംഗം');
              return Text(
                displayName,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.amber, // Golden Name
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          Text(
            AppStrings.of(context, 'ageYears', args: {'age': '${profile.age}'}),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 8),
          // Mother's Tharavad (App Rule: തറവാട്: strictly displays Mother's Tharavad)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'തറവാട്: $motherTharavad',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.amberAccent,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (MockData().currentUser != null &&
              MockData().currentUser!.id != profile.id) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: KinshipCompatibilityBadge(
                result: KinshipService.instance.checkMoietyCompatibility(
                  MockData().currentUser!,
                  profile,
                ),
                isCompact: true,
              ),
            ),
          ],
          if (fatherTharavad.isNotEmpty &&
              fatherTharavad != 'Kurichiyar' &&
              fatherTharavad != 'Not Provided') ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                isMl ? 'പിതൃ തറവാട്: $fatherTharavad' : 'Father\'s Tharavadu: $fatherTharavad',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: Colors.white54,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          const SizedBox(height: 16),
          // Active Scannable/Generated QR Code Centered at the Bottom
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber.shade400, width: 2),
            ),
            child: QrImageView(
              data: deepLinkUrl,
              version: QrVersions.auto,
              size: 90.0,
              backgroundColor: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          // Interactive Likes & Comments inside Card
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final likedBy =
                          (msg['liked_by'] as Set<String>?) ?? <String>{};

                      final bool wasLiked = likedBy.contains(currentUserId);
                      final bool isNowLiked = !wasLiked;

                      onLikeToggle(msg['id'].toString(), isNowLiked);
                    },
                    icon: Icon(
                      ((msg['liked_by'] as Set<String>?)?.contains(
                                currentUserId,
                              ) ??
                              false)
                          ? Icons.favorite
                          : Icons.favorite_border,
                      size: 16,
                      color: Colors.red,
                    ),
                    label: Text(
                      isMl
                          ? '${msg['likes'] ?? 0} ലൈക്കുകൾ'
                          : '${msg['likes'] ?? 0} Likes',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      backgroundColor: Colors.grey.shade900,
                      foregroundColor: Colors.amber,
                      side: BorderSide(color: Colors.amber.shade700, width: 1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Builder(
                  builder: (ctx) {
                    final commentCount =
                        (msg['comments'] as List?)?.length ?? 0;
                    final bool hasComments = commentCount > 0;
                    return Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => onCommentTap(msg),
                        icon: Icon(
                          Icons.comment_outlined,
                          size: 16,
                          color: hasComments
                              ? Colors.teal.shade300
                              : Colors.amber,
                        ),
                        label: Text(
                          isMl
                              ? '$commentCount കമന്റുകൾ'
                              : '$commentCount Comments',
                          style: TextStyle(
                            fontWeight: hasComments
                                ? FontWeight.w700
                                : FontWeight.bold,
                            fontSize: 11,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 8,
                          ),
                          backgroundColor: hasComments
                              ? Colors.teal.withValues(alpha: 0.15)
                              : Colors.grey.shade900,
                          foregroundColor: hasComments
                              ? Colors.teal.shade300
                              : Colors.amber,
                          side: BorderSide(
                            color: hasComments
                                ? Colors.teal.shade400
                                : Colors.amber.shade700,
                            width: 1,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // View Full Profile Button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Listener(
              onPointerDown: (_) {
                if (photoUrl.isNotEmpty) {
                  PredictiveCacheService.instance.prewarmUrl(context, photoUrl);
                }
              },
              child: ElevatedButton.icon(
                onPressed: () {
                  if (targetId.isNotEmpty) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProfileDetailPage(profileId: targetId),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.person_search, size: 18),
                label: Text(
                  AppLocalizations.of(context)?.viewFullProfile ??
                      'View Full Profile',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF000080),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
