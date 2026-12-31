import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/models/models.dart';
import '../../../core/widgets/navigate_to_house_button.dart';
import '../../../widgets/profile/paywall_privacy_lock_card.dart';
import '../../../widgets/profile/locked_phone_number_widget.dart';

/// Modular zero-mix profile detail grid using AppStrings.
class ProfileInfoGridWidget extends StatelessWidget {
  final UserProfile profile;
  final bool isGuest;
  final bool isLocked;
  final bool isMutualAccepted;
  final VoidCallback onUpgrade;

  const ProfileInfoGridWidget({
    super.key,
    required this.profile,
    required this.isGuest,
    required this.isLocked,
    this.isMutualAccepted = false,
    required this.onUpgrade,
  });

  Widget _sectionHeader(IconData icon, String title, Color color) => Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(title, softWrap: true,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5, color: color))),
        ],
      );

  String _localizeVal(BuildContext context, String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'any') return AppStrings.of(context, 'anyValue');
    if (lower == 'yes') return AppStrings.of(context, 'yes');
    if (lower == 'no') return AppStrings.of(context, 'no');
    if (lower == 'none') return AppStrings.of(context, 'noneLabel');
    return raw;
  }

  Widget _row(BuildContext context, String labelKey, String value, {bool isLockedRow = false, Widget? trailing}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 7.0),
        child: GestureDetector(
          onTap: isLockedRow ? onUpgrade : null,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: Text(AppStrings.of(context, labelKey), softWrap: true,
                style: const TextStyle(color: Colors.black54, fontSize: 13.5))),
            const SizedBox(width: 8),
            Expanded(flex: 6, child: Align(
              alignment: Alignment.centerRight,
              child: isLockedRow
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.lock, size: 14, color: Colors.amber),
                      const SizedBox(width: 4),
                      Flexible(child: Text(AppStrings.of(context, 'upgradePlan'),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.amber, fontStyle: FontStyle.italic, fontSize: 12))),
                    ])
                  : (trailing ?? Text(_localizeVal(context, value), textAlign: TextAlign.end, softWrap: true,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Colors.black87))),
            )),
          ]),
        ),
      );

  Widget _chips(List<String> items, Color color) => Wrap(
        alignment: WrapAlignment.end, spacing: 6, runSpacing: 4,
        children: items.map((item) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Text(item, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        )).toList(),
      );

  @override
  Widget build(BuildContext context) {
    String t(String k) => AppStrings.of(context, k);
    final na = t('notAvailable');
    final yes = t('yes');
    final no = t('no');
    final dobStr = profile.dob != null ? ' (${profile.dob!.day}/${profile.dob!.month}/${profile.dob!.year})' : '';
    final ageVal = '${AppStrings.of(context, 'ageYears', args: {'age': '${profile.age}'})}$dobStr';
    final childrenExtra = (profile.boysCount > 0 || profile.girlsCount > 0)
        ? ' (${profile.boysCount} ${t('boysLabel')}, ${profile.girlsCount} ${t('girlsLabel')})'
        : '';

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (profile.id.trim().isNotEmpty && profile.id != 'guest') ...[
            LockedPhoneNumberWidget(
              targetUserId: profile.id,
              label: 'Contact number',
            ),
            const SizedBox(height: 8),
          ],
          _sectionHeader(Icons.badge_outlined, t('personalDetails'), const Color(0xFF000080)),
          const SizedBox(height: 8),
          _row(context, 'maritalStatus', profile.maritalStatus.name.toUpperCase()),
          if (profile.profileFor?.isNotEmpty == true) _row(context, 'profileCreatedFor', profile.profileFor!),
          _row(context, 'ageLabel', ageVal),
          if (profile.motherTongue?.isNotEmpty == true) _row(context, 'motherTongue', profile.motherTongue!),
          if (profile.languagesKnown.isNotEmpty) _row(context, 'languagesKnown', '', trailing: _chips(profile.languagesKnown, const Color(0xFF000080))),
          if (profile.coreValues.isNotEmpty) _row(context, 'coreValues', '', trailing: _chips(profile.coreValues, Colors.teal)),
          _row(context, 'heightWeight', '${profile.height ?? "-"} / ${profile.weight ?? "-"}'),
          _row(context, 'bloodGroup', profile.bloodGroup ?? '-'),
          _row(context, 'physicalStatus', profile.physicalStatus),
          if (profile.smokingHabit?.isNotEmpty == true) _row(context, 'smokingHabit', profile.smokingHabit!),
          if (profile.drinkingHabit?.isNotEmpty == true) _row(context, 'drinkingHabit', profile.drinkingHabit!),
          if (profile.hobbies.isNotEmpty) _row(context, 'hobbiesInterests', '', trailing: _chips(profile.hobbies, Colors.indigo)),
          if (profile.bio?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity, padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.blueGrey.shade100)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${t('aboutMeLabel')}:', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blueGrey)),
                const SizedBox(height: 4),
                Text(profile.bio!, style: const TextStyle(fontSize: 13, color: Colors.black87, fontStyle: FontStyle.italic)),
              ]),
            ),
          ],
          const Divider(height: 28),
          _sectionHeader(Icons.school_outlined, t('educationCareer'), const Color(0xFF000080)),
          const SizedBox(height: 8),
          _row(context, 'education', profile.educationLevel ?? na),
          if (profile.educationOtherText?.trim().isNotEmpty == true) _row(context, 'specializationDetails', profile.educationOtherText!),
          if (profile.careerSector?.trim().isNotEmpty == true) _row(context, 'careerSector', profile.careerSector!),
          _row(context, 'jobDesignation', profile.job.isNotEmpty ? profile.job : na,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: Text(profile.job.isNotEmpty ? profile.job : na,
                  overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5))),
              if (profile.isJobVerified) ...[const SizedBox(width: 4), const Icon(Icons.verified, color: Colors.green, size: 16)],
            ])),
          _row(context, 'annualIncome', profile.annualIncome?.isNotEmpty == true ? profile.annualIncome! : t('notSpecified')),
          const Divider(height: 28),
          _sectionHeader(Icons.location_on_outlined, t('locationAddress'), const Color(0xFF000080)),
          const SizedBox(height: 8),
          if (isLocked) PaywallPrivacyLockCard(onUpgrade: onUpgrade) else ...[
            if (profile.houseName?.isNotEmpty == true) _row(context, 'houseName', profile.houseName!),
            _row(context, 'nativePlaceRegion', profile.region.isNotEmpty ? profile.region : t('wayanadDefault')),
            if (profile.postOffice?.isNotEmpty == true) _row(context, 'postOffice', profile.postOffice!),
            if (profile.pincode?.isNotEmpty == true) _row(context, 'pincode', profile.pincode!),
            if (profile.panchayath?.isNotEmpty == true) _row(context, 'panchayath', profile.panchayath!),
            if (profile.taluk?.isNotEmpty == true) _row(context, 'taluk', profile.taluk!),
            if (profile.district?.isNotEmpty == true) _row(context, 'district', profile.district!),
            if (profile.digipin?.isNotEmpty == true) _row(context, 'digipin', profile.digipin!),
            NavigateToHouseButton(profile: profile, isMutualAcceptedOverride: isMutualAccepted, margin: const EdgeInsets.only(top: 8, bottom: 4)),
          ],
          if (profile.maritalStatus != MaritalStatus.first) ...[
            const Divider(height: 28),
            _sectionHeader(Icons.family_restroom, t('remarriageFamilyDetails'), Colors.teal),
            const SizedBox(height: 8),
            _row(context, 'hasChildren', profile.hasChildren ? yes : no),
            if (profile.hasChildren) ...[
              _row(context, 'childrenCount', '${profile.childrenCount}$childrenExtra'),
              if (profile.childrenDetails.isNotEmpty) _row(context, 'childrenDetails',
                  profile.childrenDetails.map((c) => c['gender']?.toString() ?? '').where((s) => s.isNotEmpty).join(', ')),
              if (profile.acceptChildrenStatus?.isNotEmpty == true) _row(context, 'livingWithCustody', profile.acceptChildrenStatus!),
              _row(context, 'readyAcceptChildren', profile.readyToAcceptChildren ? yes : no),
            ],
            if (profile.adoptionPreference?.isNotEmpty == true) _row(context, 'adoptionPreference', profile.adoptionPreference!),
          ] else if (profile.firstMarriageOpenToRemarriage != null || profile.firstMarriageAdoptChildren != null || profile.firstMarriageMaxChildren != null) ...[
            const Divider(height: 28),
            _sectionHeader(Icons.favorite_border, t('marriagePreferences'), Colors.teal),
            const SizedBox(height: 8),
            if (profile.firstMarriageOpenToRemarriage?.isNotEmpty == true) _row(context, 'openToRemarriage', profile.firstMarriageOpenToRemarriage!),
            if (profile.firstMarriageAdoptChildren?.isNotEmpty == true) _row(context, 'adoptionPreference', profile.firstMarriageAdoptChildren!),
            if (profile.firstMarriageMaxChildren?.isNotEmpty == true) _row(context, 'maxChildrenPreference', profile.firstMarriageMaxChildren!),
          ],
          if (profile.groomStayWifeHouse != null || profile.brideHusbandStayHome != null || profile.residencePreference != null || profile.parentCarePreference != null || profile.timeline != null) ...[
            const Divider(height: 28),
            _sectionHeader(Icons.home_work_outlined, t('postMarriageArrangements'), Colors.teal),
            const SizedBox(height: 8),
            if (profile.gender == Gender.male && profile.groomStayWifeHouse?.isNotEmpty == true) _row(context, 'stayAtWifeHouse', profile.groomStayWifeHouse!),
            if (profile.gender == Gender.female && profile.brideHusbandStayHome?.isNotEmpty == true) _row(context, 'husbandStayAtHome', profile.brideHusbandStayHome!),
            if (profile.residencePreference?.isNotEmpty == true) _row(context, 'residencePreference', profile.residencePreference!),
            if (profile.parentCarePreference?.isNotEmpty == true) _row(context, 'parentCarePreference', profile.parentCarePreference!),
            if (profile.timeline?.isNotEmpty == true) _row(context, 'marriageTimeline', profile.timeline!),
          ],
          if (profile.prefAgeMin > 0 || profile.prefEducation?.isNotEmpty == true || profile.prefCareer?.isNotEmpty == true || profile.prefDistrict?.isNotEmpty == true || profile.prefIncome?.isNotEmpty == true || profile.prefHabits?.isNotEmpty == true) ...[
            const Divider(height: 28),
            _sectionHeader(Icons.person_search_outlined, t('partnerPreferences'), Colors.indigo),
            const SizedBox(height: 8),
            if (profile.prefAgeMin > 0 || profile.prefAgeMax > 0) _row(context, 'preferredAge', AppStrings.of(context, 'ageYears', args: {'age': '${profile.prefAgeMin} - ${profile.prefAgeMax}'})),
            if (profile.prefEducation?.isNotEmpty == true) _row(context, 'preferredEducation', profile.prefEducation!),
            if (profile.prefCareer?.isNotEmpty == true) _row(context, 'preferredCareerJob', profile.prefCareer!),
            if (profile.prefDistrict?.isNotEmpty == true) _row(context, 'preferredDistrictRegion', profile.prefDistrict!),
            if (profile.prefIncome?.isNotEmpty == true) _row(context, 'preferredIncome', profile.prefIncome!),
            if (profile.prefHabits?.isNotEmpty == true) _row(context, 'preferredHabits', profile.prefHabits!),
            _row(context, 'relocateToBrideHome', profile.prefRelocateToBrideHome ? t('willing') : t('notWilling')),
          ],
          if (profile.hasFamilyRestriction) ...[
            const Divider(height: 28),
            _sectionHeader(Icons.warning_amber_rounded, t('familyRestrictions'), Colors.deepOrange),
            const SizedBox(height: 8),
            _row(context, 'motherTharavadu', profile.mothersTarawad ?? na),
            _row(context, 'restrictedFamilies', profile.restrictedFamilies.isNotEmpty ? profile.restrictedFamilies.join(', ') : t('noneLabel')),
          ],
          const SizedBox.shrink(),
        ]),
      ),
    );
  }
}
