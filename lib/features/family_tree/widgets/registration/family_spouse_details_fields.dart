import 'package:flutter/material.dart';
import 'spouse_name_field.dart';
import 'spouse_tharavadu_dropdown.dart';
import 'husband_search_check_button.dart';
import 'spouse_phone_field.dart';
import 'deceased_member_toggle.dart';

/// Form inputs for spouse details (name, clan tharavadu, search, phone, deceased toggle)
class FamilySpouseDetailsFields extends StatelessWidget {
  final bool isFemale;
  final String spouseLabel;
  final bool isMarried;
  final TextEditingController wifeNameController;
  final FocusNode spouseNameFocusNode;
  final VoidCallback onSpouseEditingComplete;
  final List<Map<String, dynamic>> tharavaduList;
  final String? selectedWifeTharavaduId;
  final ValueChanged<String?> onWifeTharavaduChanged;
  final String? linkedHusbandUid;
  final bool isCheckingHusbandMatch;
  final VoidCallback onCheckHusbandMatch;
  final TextEditingController wifePhoneController;
  final bool spouseIsDeceased;
  final ValueChanged<bool> onSpouseDeceasedChanged;

  const FamilySpouseDetailsFields({
    super.key,
    required this.isFemale,
    required this.spouseLabel,
    required this.isMarried,
    required this.wifeNameController,
    required this.spouseNameFocusNode,
    required this.onSpouseEditingComplete,
    required this.tharavaduList,
    this.selectedWifeTharavaduId,
    required this.onWifeTharavaduChanged,
    this.linkedHusbandUid,
    required this.isCheckingHusbandMatch,
    required this.onCheckHusbandMatch,
    required this.wifePhoneController,
    required this.spouseIsDeceased,
    required this.onSpouseDeceasedChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SpouseNameField(
          spouseLabel: spouseLabel,
          isMarried: isMarried,
          controller: wifeNameController,
          focusNode: spouseNameFocusNode,
          onEditingComplete: onSpouseEditingComplete,
        ),
        const SizedBox(height: 12),
        SpouseTharavaduDropdown(
          spouseLabel: spouseLabel,
          isMarried: isMarried,
          selectedId: selectedWifeTharavaduId,
          tharavaduList: tharavaduList,
          onChanged: onWifeTharavaduChanged,
        ),
        if (isFemale && linkedHusbandUid == null) ...[
          const SizedBox(height: 6),
          HusbandSearchCheckButton(
            isChecking: isCheckingHusbandMatch,
            onCheck: onCheckHusbandMatch,
          ),
        ],
        if (!isFemale) ...[
          const SizedBox(height: 12),
          SpousePhoneField(controller: wifePhoneController),
        ],
        const SizedBox(height: 12),
        DeceasedMemberToggle(
          isDeceased: spouseIsDeceased,
          onChanged: onSpouseDeceasedChanged,
          title: isFemale
              ? 'ഭർത്താവ് മരിച്ചതാണോ? (Deceased Husband)'
              : 'ഭാര്യ മരിച്ചതാണോ? (Deceased Wife)',
          subtitle: isFemale
              ? 'പരേതനായ ഭർത്താവിന്റെ തറവാട് കുടുംബവൃക്ഷത്തിൽ ആദരവോടെ രേഖപ്പെടുത്തും'
              : 'പരേതയായ ഭാര്യയുടെ തറവാട് കുടുംബവൃക്ഷത്തിൽ ആദരവോടെ രേഖപ്പെടുത്തും',
          emoji: '🕊️ ',
        ),
      ],
    );
  }
}
