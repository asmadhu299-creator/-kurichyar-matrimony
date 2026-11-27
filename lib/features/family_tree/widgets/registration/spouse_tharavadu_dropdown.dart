import 'package:flutter/material.dart';
import 'tharavadu_dropdown_field.dart';

/// Autocomplete dropdown for spouse clan tharavadu selection
class SpouseTharavaduDropdown extends StatelessWidget {
  final String spouseLabel;
  final bool isMarried;
  final String? selectedId;
  final List<Map<String, dynamic>> tharavaduList;
  final ValueChanged<String?> onChanged;

  const SpouseTharavaduDropdown({
    super.key,
    required this.spouseLabel,
    required this.isMarried,
    required this.selectedId,
    required this.tharavaduList,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TharavaduDropdownField(
      labelText: '$spouseLabel തറവാട്',
      hintText: '$spouseLabel തറവാട് തിരഞ്ഞെടുക്കുക',
      prefixIcon: Icons.home_work_outlined,
      selectedId: selectedId,
      tharavaduList: tharavaduList,
      onChanged: onChanged,
      validator: (v) => isMarried && (v == null || v.isEmpty)
          ? '$spouseLabel തറവാട് തിരഞ്ഞെടുക്കുക'
          : null,
    );
  }
}
