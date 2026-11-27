import 'package:flutter/material.dart';
import 'family_section_card.dart';
import 'tharavadu_dropdown_field.dart';
import 'deceased_member_toggle.dart';

/// Section 2: Lineage, Clan Heritage & Parents Mapping
class FamilyParentsLineageSection extends StatelessWidget {
  final TextEditingController fatherNameController;
  final List<Map<String, dynamic>> tharavaduList;
  final String? selectedFatherTharavaduId;
  final ValueChanged<String?> onFatherTharavaduChanged;
  final bool fatherIsDeceased;
  final ValueChanged<bool> onFatherDeceasedChanged;
  final TextEditingController motherNameController;
  final String? selectedMotherTharavaduId;
  final ValueChanged<String?> onMotherTharavaduChanged;
  final bool motherIsDeceased;
  final ValueChanged<bool> onMotherDeceasedChanged;

  const FamilyParentsLineageSection({
    super.key,
    required this.fatherNameController,
    required this.tharavaduList,
    this.selectedFatherTharavaduId,
    required this.onFatherTharavaduChanged,
    required this.fatherIsDeceased,
    required this.onFatherDeceasedChanged,
    required this.motherNameController,
    this.selectedMotherTharavaduId,
    required this.onMotherTharavaduChanged,
    required this.motherIsDeceased,
    required this.onMotherDeceasedChanged,
  });

  @override
  Widget build(BuildContext context) {
    return FamilySectionCard(
      icon: Icons.account_tree_outlined,
      title: 'പാരമ്പര്യ തറവാടുകളും മാതാപിതാക്കളും',
      subtitle: 'Lineage, Clan Heritage & Parents Mapping',
      children: [
        TextFormField(
          controller: fatherNameController,
          decoration: const InputDecoration(
            labelText: 'അച്ഛന്റെ പേര്',
            hintText: 'അച്ഛന്റെ പേര് നൽകുക',
            prefixIcon: Icon(Icons.person),
          ),
        ),
        const SizedBox(height: 12),
        TharavaduDropdownField(
          labelText: 'അച്ഛന്റെ തറവാട്',
          hintText: 'അച്ഛന്റെ തറവാട് തിരഞ്ഞെടുക്കുക',
          prefixIcon: Icons.home,
          tharavaduList: tharavaduList,
          selectedId: selectedFatherTharavaduId,
          onChanged: onFatherTharavaduChanged,
          validator: (v) => v == null ? 'അച്ഛന്റെ തറവാട് തിരഞ്ഞെടുക്കുക' : null,
        ),
        const SizedBox(height: 8),
        DeceasedMemberToggle(
          isDeceased: fatherIsDeceased,
          onChanged: onFatherDeceasedChanged,
          title: 'അച്ഛൻ മരിച്ചതാണോ? (Deceased)',
          subtitle: 'പരേതനായ അച്ഛന്റെ തറവാട് കുടുംബവൃക്ഷത്തിൽ ആദരവോടെ രേഖപ്പെടുത്തും',
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: motherNameController,
          decoration: const InputDecoration(
            labelText: 'അമ്മയുടെ പേര്',
            hintText: 'അമ്മയുടെ പേര് നൽകുക',
            prefixIcon: Icon(Icons.person_outline),
          ),
        ),
        const SizedBox(height: 12),
        TharavaduDropdownField(
          labelText: 'അമ്മയുടെ തറവാട്',
          hintText: 'അമ്മയുടെ തറവാട് തിരഞ്ഞെടുക്കുക',
          prefixIcon: Icons.home_work,
          tharavaduList: tharavaduList,
          selectedId: selectedMotherTharavaduId,
          onChanged: onMotherTharavaduChanged,
          validator: (v) => v == null ? 'അമ്മയുടെ തറവാട് തിരഞ്ഞെടുക്കുക' : null,
        ),
        const SizedBox(height: 8),
        DeceasedMemberToggle(
          isDeceased: motherIsDeceased,
          onChanged: onMotherDeceasedChanged,
          title: 'അമ്മ മരിച്ചതാണോ? (Deceased)',
          subtitle: 'പരേതയായ അമ്മയുടെ തറവാട് മാതൃവംശത്തിൽ ആദരവോടെ രേഖപ്പെടുത്തും',
        ),
      ],
    );
  }
}
