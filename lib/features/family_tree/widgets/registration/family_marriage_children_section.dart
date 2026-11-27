import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';
import 'family_section_card.dart';
import 'linked_husband_banner.dart';
import 'family_spouse_details_fields.dart';
import 'family_children_list_section.dart';

/// Section 4: Marital Status, Spouse & Lineage Descendants
class FamilyMarriageChildrenSection extends StatelessWidget {
  final bool isMarried;
  final ValueChanged<bool> onIsMarriedChanged;
  final bool isFemale;
  final String spouseLabel;
  final String? linkedHusbandUid;
  final Map<String, dynamic>? matchedHusbandData;
  final VoidCallback onUnlinkHusband;
  final TextEditingController wifeNameController;
  final FocusNode spouseNameFocusNode;
  final VoidCallback onSpouseEditingComplete;
  final List<Map<String, dynamic>> tharavaduList;
  final String? selectedWifeTharavaduId;
  final ValueChanged<String?> onWifeTharavaduChanged;
  final bool isCheckingHusbandMatch;
  final VoidCallback onCheckHusbandMatch;
  final TextEditingController wifePhoneController;
  final bool spouseIsDeceased;
  final ValueChanged<bool> onSpouseDeceasedChanged;
  final List<Map<String, dynamic>> childrenList;
  final VoidCallback onAddChild;
  final Widget Function(BuildContext context, int index, Map<String, dynamic> child)
      buildChildItem;

  const FamilyMarriageChildrenSection({
    super.key,
    required this.isMarried,
    required this.onIsMarriedChanged,
    required this.isFemale,
    required this.spouseLabel,
    this.linkedHusbandUid,
    this.matchedHusbandData,
    required this.onUnlinkHusband,
    required this.wifeNameController,
    required this.spouseNameFocusNode,
    required this.onSpouseEditingComplete,
    required this.tharavaduList,
    this.selectedWifeTharavaduId,
    required this.onWifeTharavaduChanged,
    required this.isCheckingHusbandMatch,
    required this.onCheckHusbandMatch,
    required this.wifePhoneController,
    required this.spouseIsDeceased,
    required this.onSpouseDeceasedChanged,
    required this.childrenList,
    required this.onAddChild,
    required this.buildChildItem,
  });

  @override
  Widget build(BuildContext context) {
    return FamilySectionCard(
      icon: Icons.favorite_rounded,
      title: 'വിവാഹ വിവരങ്ങളും കുട്ടികളും',
      subtitle: 'Marital Status, Spouse & Lineage Descendants',
      trailing: Switch(
        value: isMarried,
        activeThumbColor: RegistrationTheme.goldPrimary,
        activeTrackColor: RegistrationTheme.primaryNavy,
        onChanged: onIsMarriedChanged,
      ),
      children: [
        Row(
          children: [
            Icon(
              isMarried ? Icons.favorite : Icons.favorite_border,
              color: isMarried ? Colors.red.shade400 : RegistrationTheme.textMuted,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isFemale
                    ? 'വിവാഹിതയാണോ? (Is Married?)'
                    : 'വിവാഹിതനാണോ? (Is Married?)',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: RegistrationTheme.primaryNavy,
                ),
              ),
            ),
          ],
        ),
        if (isMarried) ...[
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 12),
          if (linkedHusbandUid != null)
            LinkedHusbandBanner(
              matchedHusbandData: matchedHusbandData,
              fallbackHusbandName: wifeNameController.text,
              onUnlink: onUnlinkHusband,
            ),
          FamilySpouseDetailsFields(
            isFemale: isFemale,
            spouseLabel: spouseLabel,
            isMarried: isMarried,
            wifeNameController: wifeNameController,
            spouseNameFocusNode: spouseNameFocusNode,
            onSpouseEditingComplete: onSpouseEditingComplete,
            tharavaduList: tharavaduList,
            selectedWifeTharavaduId: selectedWifeTharavaduId,
            onWifeTharavaduChanged: onWifeTharavaduChanged,
            linkedHusbandUid: linkedHusbandUid,
            isCheckingHusbandMatch: isCheckingHusbandMatch,
            onCheckHusbandMatch: onCheckHusbandMatch,
            wifePhoneController: wifePhoneController,
            spouseIsDeceased: spouseIsDeceased,
            onSpouseDeceasedChanged: onSpouseDeceasedChanged,
          ),
          const SizedBox(height: 18),
          FamilyChildrenListSection(
            childrenList: childrenList,
            onAddChild: onAddChild,
            buildChildItem: buildChildItem,
          ),
        ],
      ],
    );
  }
}
