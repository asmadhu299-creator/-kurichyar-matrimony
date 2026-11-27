import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/mock_data.dart';
import '../../../widgets/profile/locked_phone_number_widget.dart';
import '../../../widgets/profile/paywall_privacy_lock_card.dart';
import '../../../core/widgets/navigate_to_house_button.dart';

class ProfileInfoGridWidget extends StatelessWidget {
  final UserProfile profile;
  final bool isGuest;
  final bool isLocked;
  final bool isPhoneRevealed;
  final bool isMutualAccepted;
  final VoidCallback onUpgrade;
  final VoidCallback onRevealPhone;

  const ProfileInfoGridWidget({
    super.key,
    required this.profile,
    required this.isGuest,
    required this.isLocked,
    required this.isPhoneRevealed,
    this.isMutualAccepted = false,
    required this.onUpgrade,
    required this.onRevealPhone,
  });

  Widget _buildDetailRow(
    String label,
    String value, {
    bool isLockedRow = false,
    Widget? trailingWidget,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7.0),
      child: GestureDetector(
        onTap: isLockedRow ? onUpgrade : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              flex: 5,
              child: Text(
                label,
                style: const TextStyle(color: Colors.black54, fontSize: 13.5),
                softWrap: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 6,
              child: Align(
                alignment: Alignment.centerRight,
                child: isLockedRow
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lock, size: 14, color: Colors.amber),
                          SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'പ്ലാൻ അപ്‌ഗ്രേഡ് ചെയ്യുക',
                              style: TextStyle(
                                color: Colors.amber,
                                fontStyle: FontStyle.italic,
                                fontSize: 12,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      )
                    : (trailingWidget ??
                        Text(
                          value,
                          textAlign: TextAlign.end,
                          softWrap: true,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: Colors.black87,
                          ),
                        )),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChipList(List<String> items, Color color) {
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 6,
      runSpacing: 4,
      children: items.map((item) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Text(
            item,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ================= 1. BASIC & PERSONAL DETAILS =================
            Row(
              children: const [
                Icon(Icons.badge_outlined, size: 20, color: Color(0xFF000080)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Personal Details (വ്യക്തിഗത വിവരങ്ങൾ)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15.5,
                      color: Color(0xFF000080),
                    ),
                    softWrap: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildDetailRow(
              'Marital Status (വൈവാഹികാവസ്ഥ)',
              profile.maritalStatus.name.toUpperCase(),
            ),
            if (profile.profileFor != null && profile.profileFor!.isNotEmpty)
              _buildDetailRow(
                'Profile Created For (പ്രൊഫൈൽ ആർക്കുവേണ്ടി)',
                profile.profileFor!,
              ),
            _buildDetailRow(
              'Age (പ്രായം)',
              '${profile.age} വയസ്സ്${profile.dob != null ? ' (${profile.dob!.day}/${profile.dob!.month}/${profile.dob!.year})' : ''}',
            ),
            if (profile.motherTongue != null && profile.motherTongue!.isNotEmpty)
              _buildDetailRow(
                'Mother Tongue (മാതൃഭാഷ)',
                profile.motherTongue!,
              ),
            if (profile.languagesKnown.isNotEmpty)
              _buildDetailRow(
                'Languages Known (അറിയാവുന്ന ഭാഷകൾ)',
                '',
                trailingWidget: _buildChipList(
                  profile.languagesKnown,
                  const Color(0xFF000080),
                ),
              ),
            if (profile.coreValues.isNotEmpty)
              _buildDetailRow(
                'Core Values (പ്രധാന മൂല്യങ്ങൾ)',
                '',
                trailingWidget: _buildChipList(
                  profile.coreValues,
                  Colors.teal,
                ),
              ),
            _buildDetailRow(
              'Height / Weight (ഉയരം / ഭാരം)',
              '${profile.height ?? "-"} / ${profile.weight ?? "-"}',
            ),
            _buildDetailRow(
              'Blood Group (രക്തഗ്രൂപ്പ്)',
              profile.bloodGroup ?? '-',
            ),
            _buildDetailRow(
              'Physical Status (ശാരീരികാവസ്ഥ)',
              profile.physicalStatus,
            ),
            if (profile.smokingHabit != null && profile.smokingHabit!.isNotEmpty)
              _buildDetailRow(
                'Smoking Habit (പുകവലി ശീലം)',
                profile.smokingHabit!,
              ),
            if (profile.drinkingHabit != null && profile.drinkingHabit!.isNotEmpty)
              _buildDetailRow(
                'Drinking Habit (മദ്യപാന ശീലം)',
                profile.drinkingHabit!,
              ),
            if (profile.hobbies.isNotEmpty)
              _buildDetailRow(
                'Hobbies & Interests (വിനോദങ്ങൾ)',
                '',
                trailingWidget: _buildChipList(
                  profile.hobbies,
                  Colors.indigo,
                ),
              ),
            if (profile.bio != null && profile.bio!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.blueGrey.shade100),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'About Me (വിവരണം):',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.blueGrey,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile.bio!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black87,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // ================= 2. EDUCATION & CAREER =================
            const Divider(height: 28),
            Row(
              children: const [
                Icon(Icons.school_outlined, size: 20, color: Color(0xFF000080)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Education & Career (വിദ്യാഭ്യാസം & തൊഴിൽ)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15.5,
                      color: Color(0xFF000080),
                    ),
                    softWrap: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildDetailRow(
              'Education (വിദ്യാഭ്യാസം)',
              profile.educationLevel ?? 'N/A',
            ),
            if (profile.educationOtherText != null &&
                profile.educationOtherText!.trim().isNotEmpty)
              _buildDetailRow(
                'Specialization / Details (വിദ്യാഭ്യാസ വിവരങ്ങൾ)',
                profile.educationOtherText!,
              ),
            if (profile.careerSector != null &&
                profile.careerSector!.trim().isNotEmpty)
              _buildDetailRow(
                'Career Sector (തൊഴിൽ മേഖല)',
                profile.careerSector!,
              ),
            _buildDetailRow(
              'Job / Designation (തൊഴിൽ)',
              profile.job.isNotEmpty ? profile.job : 'N/A',
              trailingWidget: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      profile.job.isNotEmpty ? profile.job : 'N/A',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (profile.isJobVerified) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.verified, color: Colors.green, size: 16),
                  ],
                ],
              ),
            ),
            _buildDetailRow(
              'Annual Income (വാർഷിക വരുമാനം)',
              profile.annualIncome?.isNotEmpty == true
                  ? profile.annualIncome!
                  : 'രേഖപ്പെടുത്തിയിട്ടില്ല',
            ),

            // ================= 3. LOCATION & FULL ADDRESS =================
            const Divider(height: 28),
            Row(
              children: const [
                Icon(Icons.location_on_outlined, size: 20, color: Color(0xFF000080)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Location & Address (വിലാസ വിവരങ്ങൾ)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15.5,
                      color: Color(0xFF000080),
                    ),
                    softWrap: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (isLocked) ...[
              PaywallPrivacyLockCard(onUpgrade: onUpgrade),
            ] else ...[
              if (profile.houseName != null && profile.houseName!.isNotEmpty)
                _buildDetailRow(
                  'House Name (വീട്ടുപേര്)',
                  profile.houseName!,
                ),
              _buildDetailRow(
                'Native Place / Region (സ്വദേശം / പ്രദേശം)',
                profile.region.isNotEmpty ? profile.region : 'Wayanad',
              ),
              if (profile.postOffice != null && profile.postOffice!.isNotEmpty)
                _buildDetailRow(
                  'Post Office (പോസ്റ്റ് ഓഫീസ്)',
                  profile.postOffice!,
                ),
              if (profile.pincode != null && profile.pincode!.isNotEmpty)
                _buildDetailRow(
                  'Pincode (പിൻകോഡ്)',
                  profile.pincode!,
                ),
              if (profile.panchayath != null && profile.panchayath!.isNotEmpty)
                _buildDetailRow(
                  'Panchayath (ഗ്രാമപഞ്ചായത്ത്)',
                  profile.panchayath!,
                ),
              if (profile.taluk != null && profile.taluk!.isNotEmpty)
                _buildDetailRow(
                  'Taluk (താലൂക്ക്)',
                  profile.taluk!,
                ),
              if (profile.district != null && profile.district!.isNotEmpty)
                _buildDetailRow(
                  'District (ജില്ല)',
                  profile.district!,
                ),
              if (profile.digipin != null && profile.digipin!.isNotEmpty)
                _buildDetailRow(
                  'DigiPIN',
                  profile.digipin!,
                ),
              NavigateToHouseButton(
                profile: profile,
                isMutualAcceptedOverride: isMutualAccepted,
                margin: const EdgeInsets.only(top: 8, bottom: 4),
              ),
            ],

            // ================= 4. MARITAL HISTORY & PREFERENCES =================
            if (profile.maritalStatus != MaritalStatus.first) ...[
              const Divider(height: 28),
              Row(
                children: const [
                  Icon(Icons.family_restroom, size: 20, color: Colors.teal),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Remarriage & Family Details (പുനർവിവാഹ വിവരങ്ങൾ)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                        color: Colors.teal,
                      ),
                      softWrap: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildDetailRow(
                'Has Children (കുട്ടികളുണ്ടോ)',
                profile.hasChildren ? 'Yes' : 'No',
              ),
              if (profile.hasChildren) ...[
                _buildDetailRow(
                  'Children Count (കുട്ടികളുടെ എണ്ണം)',
                  '${profile.childrenCount}${profile.boysCount > 0 || profile.girlsCount > 0 ? " (${profile.boysCount} ആൺ, ${profile.girlsCount} പെൺ)" : ""}',
                ),
                if (profile.childrenDetails.isNotEmpty)
                  _buildDetailRow(
                    'Children Details',
                    profile.childrenDetails
                        .map((c) => c['gender']?.toString() ?? '')
                        .where((s) => s.isNotEmpty)
                        .join(', '),
                  ),
                if (profile.acceptChildrenStatus != null &&
                    profile.acceptChildrenStatus!.isNotEmpty)
                  _buildDetailRow(
                    'Living With / Custody (കുട്ടികൾ ആർക്കൊപ്പം)',
                    profile.acceptChildrenStatus!,
                  ),
                _buildDetailRow(
                  'Ready to Accept Partner\'s Children (പങ്കാളിയുടെ കുട്ടികളെ സ്വീകരിക്കുമോ)',
                  profile.readyToAcceptChildren ? 'Yes' : 'No',
                ),
              ],
              if (profile.adoptionPreference != null &&
                  profile.adoptionPreference!.isNotEmpty)
                _buildDetailRow(
                  'Adoption Preference (കുട്ടികളെ ദത്തെടുക്കൽ)',
                  profile.adoptionPreference!,
                ),
            ] else if (profile.firstMarriageOpenToRemarriage != null ||
                profile.firstMarriageAdoptChildren != null ||
                profile.firstMarriageMaxChildren != null) ...[
              const Divider(height: 28),
              Row(
                children: const [
                  Icon(Icons.favorite_border, size: 20, color: Colors.teal),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Marriage Preferences (വിവാഹ മുൻഗണനകൾ)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                        color: Colors.teal,
                      ),
                      softWrap: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (profile.firstMarriageOpenToRemarriage != null &&
                  profile.firstMarriageOpenToRemarriage!.isNotEmpty)
                _buildDetailRow(
                  'Open to Remarriage? (പുനർവിവാഹത്തിന് താല്പര്യമുണ്ടോ)',
                  profile.firstMarriageOpenToRemarriage!,
                ),
              if (profile.firstMarriageAdoptChildren != null &&
                  profile.firstMarriageAdoptChildren!.isNotEmpty)
                _buildDetailRow(
                  'Adoption Preference (കുട്ടികളെ ദത്തെടുക്കൽ)',
                  profile.firstMarriageAdoptChildren!,
                ),
              if (profile.firstMarriageMaxChildren != null &&
                  profile.firstMarriageMaxChildren!.isNotEmpty)
                _buildDetailRow(
                  'Max Children Preference',
                  profile.firstMarriageMaxChildren!,
                ),
            ],

            // ================= 5. POST-MARRIAGE LIVING ARRANGEMENTS =================
            if (profile.groomStayWifeHouse != null ||
                profile.brideHusbandStayHome != null ||
                profile.residencePreference != null ||
                profile.parentCarePreference != null ||
                profile.timeline != null) ...[
              const Divider(height: 28),
              Row(
                children: const [
                  Icon(Icons.home_work_outlined, size: 20, color: Colors.teal),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Post-Marriage Arrangements (വിവാഹശേഷമുള്ള ക്രമീകരണങ്ങൾ)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                        color: Colors.teal,
                      ),
                      softWrap: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (profile.gender == Gender.male &&
                  profile.groomStayWifeHouse != null &&
                  profile.groomStayWifeHouse!.isNotEmpty)
                _buildDetailRow(
                  'Stay at Wife\'s House? (ഭാര്യയുടെ വീട്ടിൽ താമസം)',
                  profile.groomStayWifeHouse!,
                ),
              if (profile.gender == Gender.female &&
                  profile.brideHusbandStayHome != null &&
                  profile.brideHusbandStayHome!.isNotEmpty)
                _buildDetailRow(
                  'Husband Stay at Home? (ഭർത്താവ് വീട്ടിൽ താമസം)',
                  profile.brideHusbandStayHome!,
                ),
              if (profile.residencePreference != null &&
                  profile.residencePreference!.isNotEmpty)
                _buildDetailRow(
                  'Residence Preference (താമസ മുൻഗണന)',
                  profile.residencePreference!,
                ),
              if (profile.parentCarePreference != null &&
                  profile.parentCarePreference!.isNotEmpty)
                _buildDetailRow(
                  'Parent Care Preference (മാതാപിതാക്കളുടെ സംരക്ഷണം)',
                  profile.parentCarePreference!,
                ),
              if (profile.timeline != null && profile.timeline!.isNotEmpty)
                _buildDetailRow(
                  'Marriage Timeline (വിവാഹ സമയം)',
                  profile.timeline!,
                ),
            ],

            // ================= 6. PARTNER PREFERENCES =================
            if (profile.prefAgeMin > 0 ||
                (profile.prefEducation != null && profile.prefEducation!.isNotEmpty) ||
                (profile.prefCareer != null && profile.prefCareer!.isNotEmpty) ||
                (profile.prefDistrict != null && profile.prefDistrict!.isNotEmpty) ||
                (profile.prefIncome != null && profile.prefIncome!.isNotEmpty) ||
                (profile.prefHabits != null && profile.prefHabits!.isNotEmpty)) ...[
              const Divider(height: 28),
              Row(
                children: const [
                  Icon(Icons.person_search_outlined, size: 20, color: Colors.indigo),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Partner Preferences (പങ്കാളിയെക്കുറിച്ചുള്ള പ്രതീക്ഷകൾ)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                        color: Colors.indigo,
                      ),
                      softWrap: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (profile.prefAgeMin > 0 || profile.prefAgeMax > 0)
                _buildDetailRow(
                  'Preferred Age (പ്രായ പരിധി)',
                  '${profile.prefAgeMin} - ${profile.prefAgeMax} വയസ്സ്',
                ),
              if (profile.prefEducation != null && profile.prefEducation!.isNotEmpty)
                _buildDetailRow(
                  'Preferred Education (വിദ്യാഭ്യാസം)',
                  profile.prefEducation!,
                ),
              if (profile.prefCareer != null && profile.prefCareer!.isNotEmpty)
                _buildDetailRow(
                  'Preferred Career / Job (തൊഴിൽ)',
                  profile.prefCareer!,
                ),
              if (profile.prefDistrict != null && profile.prefDistrict!.isNotEmpty)
                _buildDetailRow(
                  'Preferred District / Region (ജില്ല / പ്രദേശം)',
                  profile.prefDistrict!,
                ),
              if (profile.prefIncome != null && profile.prefIncome!.isNotEmpty)
                _buildDetailRow(
                  'Preferred Income (വരുമാനം)',
                  profile.prefIncome!,
                ),
              if (profile.prefHabits != null && profile.prefHabits!.isNotEmpty)
                _buildDetailRow(
                  'Preferred Habits (ശീലങ്ങൾ)',
                  profile.prefHabits!,
                ),
              _buildDetailRow(
                'Relocate to Bride\'s Home? (പെൺവീട്ടിൽ താമസം)',
                profile.prefRelocateToBrideHome ? 'താല്പര്യമുണ്ട് (Yes)' : 'താല്പര്യമില്ല (No)',
              ),
            ],

            // ================= 7. FAMILY RESTRICTIONS =================
            if (profile.hasFamilyRestriction) ...[
              const Divider(height: 28),
              Row(
                children: const [
                  Icon(Icons.warning_amber_rounded, size: 20, color: Colors.deepOrange),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Family Restrictions (കുടുംബ നിയന്ത്രണങ്ങൾ)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                        color: Colors.deepOrange,
                      ),
                      softWrap: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildDetailRow(
                'Mother\'s Tarawad',
                profile.mothersTarawad ?? 'N/A',
              ),
              _buildDetailRow(
                'Restricted Families',
                profile.restrictedFamilies.isNotEmpty
                    ? profile.restrictedFamilies.join(', ')
                    : 'None',
              ),
            ],

            // ================= 8. CONTACT NUMBER / PAYWALL =================
            Builder(
              builder: (context) {
                String? currentUserId;
                try {
                  currentUserId = FirebaseAuth.instance.currentUser?.uid;
                } catch (_) {}
                final bool isOwnProfile = (currentUserId != null && currentUserId == profile.id) ||
                                          (MockData().currentUser?.id == profile.id);

                final fullPhoneNumber = profile.gender == Gender.female
                    ? (profile.guardianPhone?.isNotEmpty == true
                          ? profile.guardianPhone!
                          : (profile.publicDisplayNumber ?? 'നമ്പർ ലഭ്യമല്ല'))
                    : (profile.publicDisplayNumber?.isNotEmpty == true
                          ? profile.publicDisplayNumber!
                          : (profile.guardianPhone ?? 'നമ്പർ ലഭ്യമല്ല'));

                // 1. സ്വന്തം പ്രൊഫൈൽ ആണെങ്കിൽ നമ്പർ നേരിട്ട് കാണിക്കുക:
                if (isOwnProfile) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Divider(height: 28),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFE8F5E9),
                          child: Icon(Icons.phone, color: Colors.green),
                        ),
                        title: const Text(
                          'Contact Number (സ്വന്തം നമ്പർ)',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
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
                    ],
                  );
                }

                // 2. മറ്റുള്ളവരുടെ പ്രൊഫൈൽ ആണെങ്കിൽ മാത്രം ലോക്ക് കാർഡും അൺലോക്ക് ബട്ടണും കാണിക്കുക:
                return Column(
                  children: [
                    const Divider(height: 28),
                    LockedPhoneNumberWidget(
                      targetUserId: profile.id,
                      phoneNumber: fullPhoneNumber,
                      isAlreadyUnlocked: !isLocked,
                      label: profile.gender == Gender.female
                          ? 'Guardian Phone (രക്ഷാധികാരിയുടെ ഫോൺ)'
                          : 'Phone Number (ഫോൺ നമ്പർ)',
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
