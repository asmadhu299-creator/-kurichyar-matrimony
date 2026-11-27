import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import '../../core/widgets/clan_display_widget.dart';
import 'locked_phone_number_widget.dart';
import 'preferences_section.dart';

class ProfileDetailsSectionsWidget extends StatelessWidget {
  final UserProfile me;

  const ProfileDetailsSectionsWidget({super.key, required this.me});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Personal & Physical Details
        Card(
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.person, size: 18, color: Colors.indigo),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Personal & Physical Details',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24),
                if (me.fatherName != null && me.fatherName!.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE8F0FE),
                      child: Icon(Icons.man, color: Color(0xFF000080)),
                    ),
                    title: const Text(
                      'Father\'s Name',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Row(
                      children: [
                        Flexible(
                          child: Text(
                            me.fatherName!,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (me.isFatherDeceased) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'അന്തരിച്ചു (Late)',
                              style: TextStyle(fontSize: 11, color: Colors.black54),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (me.motherName != null && me.motherName!.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFFCE8E6),
                      child: Icon(Icons.woman, color: Colors.redAccent),
                    ),
                    title: const Text(
                      'Mother\'s Name',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Row(
                      children: [
                        Flexible(
                          child: Text(
                            me.motherName!,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (me.isMotherDeceased) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'അന്തരിച്ചു (Late)',
                              style: TextStyle(fontSize: 11, color: Colors.black54),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                // 1. Conditional Rendering for Spouse & Children
                // Only show spouse and children sections if valid data exists (ഭർത്താവ് / പങ്കാളി ഉള്ളപ്പോൾ മാത്രം)
                () {
                  final String? husbandOrSpouse = (me.spouseName?.trim().isNotEmpty == true)
                      ? me.spouseName
                      : (me.rawProfileData?['husband_name']?.toString() ??
                          me.rawProfileData?['husband']?.toString() ??
                          me.rawProfileData?['husbandName']?.toString());
                  final bool hasSpouse = husbandOrSpouse != null &&
                      husbandOrSpouse.trim().isNotEmpty &&
                      husbandOrSpouse != 'പങ്കാളി' &&
                      husbandOrSpouse != 'ഇല്ല';

                  if (hasSpouse) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: me.gender == Gender.female
                            ? const Color(0xFFE8F0FE)
                            : const Color(0xFFE8F5E9),
                        child: Icon(
                          me.gender == Gender.female ? Icons.person : Icons.people_outline,
                          color: me.gender == Gender.female
                              ? const Color(0xFF000080)
                              : const Color(0xFF2E7D32),
                        ),
                      ),
                      title: Text(
                        me.gender == Gender.female ? 'Husband Name (ഭർത്താവ്)' : 'Spouse Name (പങ്കാളി)',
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
                    );
                  }
                  return const SizedBox.shrink();
                }(),
                if (me.houseName != null && me.houseName!.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'House Name / Address',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      [
                        me.houseName,
                        if (me.postOffice != null && me.postOffice!.isNotEmpty) 'PO: ${me.postOffice}',
                        if (me.pincode != null && me.pincode!.isNotEmpty) 'PIN: ${me.pincode}',
                        if (me.panchayath != null && me.panchayath!.isNotEmpty) 'Panchayath: ${me.panchayath}',
                        if (me.taluk != null && me.taluk!.isNotEmpty) 'Taluk: ${me.taluk}',
                        if (me.district != null && me.district!.isNotEmpty) 'District: ${me.district}',
                        if (me.region.isNotEmpty) me.region,
                      ].where((s) => s != null && s.isNotEmpty).join(', '),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                if (me.motherTongue != null && me.motherTongue!.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Mother Tongue',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      me.motherTongue!,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                if (me.languagesKnown.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Languages Known',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      me.languagesKnown.join(', '),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                if (me.coreValues.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Core Values',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      me.coreValues.join(', '),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                if (me.height != null || me.weight != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Height / Weight',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      '${me.height ?? "-"} / ${me.weight ?? "-"}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                if (me.bloodGroup != null ||
                    me.physicalStatus != 'Normal / Fit')
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Blood Group / Physical Status',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      '${me.bloodGroup ?? "-"} / ${me.physicalStatus}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                if (me.educationLevel != null && me.educationLevel!.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Education',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      [
                        me.educationLevel,
                        if (me.educationOtherText != null && me.educationOtherText!.isNotEmpty)
                          me.educationOtherText!,
                      ].join(' - '),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                if (me.job.isNotEmpty || me.annualIncome?.isNotEmpty == true)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Occupation & Annual Income',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Row(
                      children: [
                        Expanded(
                          child: Text(
                            [
                              if (me.careerSector != null && me.careerSector!.isNotEmpty)
                                me.careerSector!,
                              if (me.job.isNotEmpty) me.job,
                              if (me.annualIncome?.isNotEmpty == true) '₹${me.annualIncome}',
                            ].join(' • '),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                            softWrap: true,
                          ),
                        ),
                        if (me.isJobVerified) ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.verified, color: Colors.green, size: 16),
                        ],
                      ],
                    ),
                  ),
                if (me.smokingHabit != null || me.drinkingHabit != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Habits',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      'Smoking: ${me.smokingHabit ?? "No"} • Drinking: ${me.drinkingHabit ?? "No"}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                if (me.hobbies.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Hobbies & Interests',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      me.hobbies.join(', '),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                if (me.bio != null && me.bio!.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'About Me',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      me.bio!,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Locked Clan Information Card
        Card(
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.lock, size: 18, color: Colors.grey),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Locked Lineage Info',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Father and Mother clans cannot be changed after registration as they alter the exogamy matching rules and out-of-caste status.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const Divider(height: 24),

                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFE8F0FE),
                        child: Icon(Icons.shield, color: Color(0xFF000080)),
                      ),
                      title: const Text(
                        'Father\'s Clan',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: ClanDisplayWidget(
                        clanId: me.fatherClanId,
                        clanName: me.fatherTharavadu,
                        isFatherClan: true,
                        showMoietyBadge: true,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF000080),
                        ),
                      ),
                    ),

                    const Divider(height: 16),

                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFFCE8E6),
                        child: Icon(Icons.shield, color: Colors.redAccent),
                      ),
                      title: const Text(
                        'Mother\'s Clan',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: ClanDisplayWidget(
                        clanId: me.motherClanId,
                        clanName: me.motherTharavadu,
                        isMotherClan: true,
                        showMoietyBadge: true,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.redAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 16),

        if (me.maritalStatus != MaritalStatus.first) ...[
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(
                        Icons.family_restroom,
                        size: 18,
                        color: Colors.indigo,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Marital & Family Preferences',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Has Children (കുട്ടികൾ ഉണ്ടോ)',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      me.hasChildren ? 'Yes (${me.childrenCount})' : 'No',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (me.hasChildren && (me.boysCount > 0 || me.girlsCount > 0))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Children Breakdown (ആൺ / പെൺ)',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: Text(
                        '${me.boysCount > 0 ? "Boys: ${me.boysCount} " : ""}${me.girlsCount > 0 ? "Girls: ${me.girlsCount}" : ""}'.trim(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  if (me.acceptChildrenStatus != null && me.acceptChildrenStatus!.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Living With / Custody (കുട്ടികൾ ആർക്കൊപ്പം)',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: Text(
                        me.acceptChildrenStatus!,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Willing to Accept Partner\'s Children (പങ്കാളിയുടെ കുട്ടികളെ സ്വീകരിക്കുമോ)',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      (me.readyToAcceptChildren || me.acceptChildrenStatus == 'YES_WILLING') ? 'Yes' : 'No',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (me.adoptionPreference != null && me.adoptionPreference!.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Adoption Preference (കുട്ടികളെ ദത്തെടുക്കൽ)',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: Text(
                        me.adoptionPreference!.replaceAll('_', ' '),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ] else if (me.firstMarriageOpenToRemarriage != null ||
            me.firstMarriageAdoptChildren != null ||
            me.firstMarriageMaxChildren != null) ...[
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.favorite_border, size: 18, color: Colors.teal),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Marriage Preferences',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  if (me.firstMarriageOpenToRemarriage != null &&
                      me.firstMarriageOpenToRemarriage!.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Open to Remarriage?',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: Text(
                        me.firstMarriageOpenToRemarriage!,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  if (me.firstMarriageAdoptChildren != null &&
                      me.firstMarriageAdoptChildren!.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Adoption Preference',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: Text(
                        me.firstMarriageAdoptChildren!,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  if (me.firstMarriageMaxChildren != null &&
                      me.firstMarriageMaxChildren!.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Max Children Preference',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: Text(
                        me.firstMarriageMaxChildren!,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        if (me.groomStayWifeHouse != null ||
            me.brideHusbandStayHome != null ||
            me.residencePreference != null ||
            me.parentCarePreference != null ||
            me.timeline != null) ...[
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.home_work_outlined, size: 18, color: Colors.teal),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Post-Marriage Arrangements',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  if (me.gender == Gender.male &&
                      me.groomStayWifeHouse != null &&
                      me.groomStayWifeHouse!.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Stay at Wife\'s House?',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: Text(
                        me.groomStayWifeHouse!,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  if (me.gender == Gender.female &&
                      me.brideHusbandStayHome != null &&
                      me.brideHusbandStayHome!.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Husband Stay at Home?',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: Text(
                        me.brideHusbandStayHome!,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  if (me.residencePreference != null &&
                      me.residencePreference!.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Residence Preference',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: Text(
                        me.residencePreference!,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  if (me.parentCarePreference != null &&
                      me.parentCarePreference!.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Parent Care Preference',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: Text(
                        me.parentCarePreference!,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  if (me.timeline != null && me.timeline!.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Marriage Timeline',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: Text(
                        me.timeline!,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        PreferencesSection(
          userAnswers: me.lifestyleAnswers,
          myAnswers: (MockData().currentUser != null && MockData().currentUser!.id != me.id)
              ? MockData().currentUser!.lifestyleAnswers
              : null,
        ),
        const SizedBox(height: 16),
        Builder(
          builder: (context) {
            String? currentUserId;
            try {
              currentUserId = FirebaseAuth.instance.currentUser?.uid;
            } catch (_) {}
            final bool isOwnProfile = (currentUserId != null && currentUserId == me.id) ||
                                      (MockData().currentUser?.id == me.id);

            final fullPhoneNumber = me.gender == Gender.female
                ? (me.guardianPhone?.isNotEmpty == true
                      ? me.guardianPhone!
                      : (me.publicDisplayNumber ?? 'നമ്പർ ലഭ്യമല്ല'))
                : (me.publicDisplayNumber?.isNotEmpty == true
                      ? me.publicDisplayNumber!
                      : (me.guardianPhone ?? 'നമ്പർ ലഭ്യമല്ല'));

            // 1. സ്വന്തം പ്രൊഫൈൽ ആണെങ്കിൽ നമ്പർ നേരിട്ട് കാണിക്കുക:
            if (isOwnProfile) {
              return Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.green.shade200),
                ),
                color: const Color(0xFFF4FBF7),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.phone, color: Colors.green),
                    title: const Text(
                      'Contact Number',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      fullPhoneNumber,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ),
              );
            }

            // 2. മറ്റുള്ളവരുടെ പ്രൊഫൈൽ ആണെങ്കിൽ മാത്രം ലോക്ക് കാർഡും അൺലോക്ക് ബട്ടണും കാണിക്കുക:
            return LockedPhoneNumberWidget(
              targetUserId: me.id,
              phoneNumber: fullPhoneNumber,
            );
          },
        ),
      ],
    );
  }

  Widget buildMatchScoreBadge(int score) {
    int percentage = score * 10; // പെർസെന്റേജ് കണക്കാക്കാൻ

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.indigo.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified, color: Colors.indigo, size: 18),
          const SizedBox(width: 6),
          Text(
            'പൊരുത്തം: $score/10 ($percentage%)',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.indigo,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
