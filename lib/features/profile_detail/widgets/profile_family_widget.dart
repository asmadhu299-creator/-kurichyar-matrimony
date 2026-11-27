import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/widgets/clan_display_widget.dart';
import '../../clan_feed/tharavadu_list.dart';

class ProfileFamilyWidget extends StatelessWidget {
  final UserProfile profile;
  final bool isGuest;
  final bool isUnlocked;
  final int adViewsCount;
  final VoidCallback onWatchAdToUnlock;
  final VoidCallback onUpgrade;
  final String? subName;
  final Map<String, dynamic>? rawProfileData;

  const ProfileFamilyWidget({
    super.key,
    required this.profile,
    required this.isGuest,
    this.isUnlocked = false,
    this.adViewsCount = 0,
    required this.onWatchAdToUnlock,
    required this.onUpgrade,
    this.subName,
    this.rawProfileData,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: TharavaduService.instance,
      builder: (context, _) {
        final fatherClan =
            (profile.fatherTharavadu != null &&
                    profile.fatherTharavadu!.isNotEmpty
                ? getClanByName(profile.fatherTharavadu!)
                : null) ??
            (profile.fatherClanId > 0 ? getClanById(profile.fatherClanId) : null);
        final motherClan =
            (profile.motherTharavadu != null &&
                    profile.motherTharavadu!.isNotEmpty
                ? getClanByName(profile.motherTharavadu!)
                : null) ??
            (profile.motherClanId > 0 ? getClanById(profile.motherClanId) : null);

        final knownHouse = (profile.houseName?.trim().isNotEmpty == true
                ? profile.houseName
                : (profile.familyDetails.houseName?.trim().isNotEmpty == true
                    ? profile.familyDetails.houseName
                    : rawProfileData?['house_name']?.toString()))
            ?.trim()
            .toLowerCase();

        String? rawSub = subName ??
            profile.motherSubTharavad ??
            profile.subName ??
            profile.subTharavadName ??
            rawProfileData?['sub_name']?.toString() ??
            rawProfileData?['subName']?.toString() ??
            rawProfileData?['sub_tharavad']?.toString() ??
            rawProfileData?['sub_taravad']?.toString() ??
            rawProfileData?['tharavadu_sub_name']?.toString() ??
            rawProfileData?['mother_sub_tharavad']?.toString();

        if (rawSub != null &&
            knownHouse != null &&
            knownHouse.isNotEmpty &&
            rawSub.trim().toLowerCase() == knownHouse) {
          rawSub = null;
        }

        final effectiveMotherSubName = rawSub;

        return Card(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Lineage Details (തറവാട് വിവരങ്ങൾ)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFF000080),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (!isUnlocked && !isGuest)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.lock, size: 12, color: Colors.amber),
                            SizedBox(width: 4),
                            Text(
                              'Locked',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.brown,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const Divider(height: 24),
                if (isGuest) ...[
                  const Center(
                    child: Column(
                      children: [
                        Icon(Icons.lock, color: Colors.grey, size: 32),
                        SizedBox(height: 8),
                        Text(
                          'Sign In to view lineage details',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ] else if (profile.verificationStatus != 'approved') ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.lock, color: Colors.orange, size: 30),
                          SizedBox(height: 10),
                          Text(
                            "അഡ്മിൻ പരിശോധനയ്ക്ക് ശേഷം മാത്രം ലഭ്യമാകും",
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else if (!isUnlocked) ...[
                  // Free user locked Tharavadu state
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber.shade300),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.lock_clock,
                          size: 32,
                          color: Color(0xFF5C3E00),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'തറവാട് വിവരങ്ങൾ ലഭ്യമാകാൻ പ്ലാൻ അപ്‌ഗ്രേഡ് ചെയ്യുക',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Color(0xFF5C3E00),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'അല്ലെങ്കിൽ 3 പരസ്യങ്ങൾ കണ്ടു സൗജന്യമായി ഈ പ്രൊഫൈലിന്റെ തറവാട് കാണാം:',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: onWatchAdToUnlock,
                                icon: const Icon(
                                  Icons.play_circle_fill,
                                  size: 16,
                                ),
                                label: Text(
                                  '3 പരസ്യങ്ങൾ കാണുക ($adViewsCount/3 Ads)',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF000080),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: onUpgrade,
                          icon: const Icon(
                            Icons.star,
                            size: 16,
                            color: Colors.amber,
                          ),
                          label: const Text(
                            'പ്ലാൻ അപ്‌ഗ്രേഡ് ചെയ്യുക (Upgrade Plan)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF5C3E00),
                            side: const BorderSide(color: Color(0xFF5C3E00)),
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 16,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // Primary Clan / Tharavad Banner with Sub-name
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9F7F3),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF000080).withValues(alpha: 0.15)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.home_outlined, size: 20, color: Color(0xFF000080)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Main Tharavadu (പ്രധാന തറവാട് & ശാഖ)',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 2),
                              ClanDisplayWidget(
                                clanId: profile.motherClanId > 0
                                    ? profile.motherClanId
                                    : (profile.fatherClanId > 0 ? profile.fatherClanId : null),
                                clanName: profile.motherTharavadu ?? profile.tharavaduName,
                                subName: effectiveMotherSubName,
                                showMoietyBadge: true,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF000080),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE8F0FE),
                      child: Icon(Icons.man, color: Color(0xFF000080)),
                    ),
                    title: const Text(
                      'Father\'s Name & Clan',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            Text(
                              profile.fatherName != null &&
                                      profile.fatherName!.isNotEmpty
                                  ? profile.fatherName!
                                  : 'രേഖപ്പെടുത്തിയിട്ടില്ല',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            if (profile.isFatherDeceased)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'അന്തരിച്ചു (Late)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.black54,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        ClanDisplayWidget(
                          clanId: profile.fatherClanId,
                          clanName: profile.fatherTharavadu,
                          subName: profile.fatherSubTharavad,
                          clan: fatherClan,
                          isFatherClan: true,
                          showMoietyBadge: true,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF000080),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFFCE8E6),
                      child: Icon(Icons.woman, color: Colors.redAccent),
                    ),
                    title: const Text(
                      'Mother\'s Name & Clan',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            Text(
                              profile.motherName != null &&
                                      profile.motherName!.isNotEmpty
                                  ? profile.motherName!
                                  : 'രേഖപ്പെടുത്തിയിട്ടില്ല',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            if (profile.isMotherDeceased)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'അന്തരിച്ചു (Late)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.black54,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        ClanDisplayWidget(
                          clanId: profile.motherClanId,
                          clanName: profile.motherTharavadu,
                          subName: effectiveMotherSubName,
                          clan: motherClan,
                          isMotherClan: true,
                          showMoietyBadge: true,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 1. Conditional Rendering for Spouse & Children
                  // Only show spouse and children sections if valid data exists (ഭർത്താവ് / പങ്കാളി ഉള്ളപ്പോൾ മാത്രം)
                  () {
                    final String? husbandOrSpouse = (profile.spouseName?.trim().isNotEmpty == true)
                        ? profile.spouseName
                        : (rawProfileData?['husband_name']?.toString() ??
                            rawProfileData?['husband']?.toString() ??
                            rawProfileData?['husbandName']?.toString() ??
                            profile.rawProfileData?['husband_name']?.toString() ??
                            profile.rawProfileData?['husband']?.toString());
                    final bool hasSpouse = husbandOrSpouse != null &&
                        husbandOrSpouse.trim().isNotEmpty &&
                        husbandOrSpouse != 'പങ്കാളി' &&
                        husbandOrSpouse != 'ഇല്ല';

                    if (hasSpouse) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Divider(height: 16),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFFE8F5E9),
                              child: Icon(
                                profile.gender == Gender.male ? Icons.woman : Icons.man,
                                color: const Color(0xFF2E7D32),
                              ),
                            ),
                            title: Text(
                              profile.gender == Gender.male ? 'ഭാര്യ (Wife)' : 'ഭർത്താവ് (Husband)',
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                            subtitle: Text(
                              husbandOrSpouse.trim(),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          if (profile.hasChildren && profile.childrenCount > 0) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F8E9),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFF81C784), width: 0.8),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.child_care, size: 18, color: Color(0xFF2E7D32)),
                                  const SizedBox(width: 8),
                                  Text(
                                    'മക്കൾ (Children): ${profile.childrenCount} പേർ',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1B5E20),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      );
                    }
                    return const SizedBox.shrink();
                  }(),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
