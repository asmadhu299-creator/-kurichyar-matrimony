import 'package:flutter/material.dart';
import 'family_category_helper.dart';

/// Reusable dropdown for selecting Kurichiyar Tharavadu clans
class TharavaduDropdownField extends StatelessWidget {
  final String labelText;
  final String hintText;
  final IconData prefixIcon;
  final List<Map<String, dynamic>> tharavaduList;
  final String? selectedId;
  final ValueChanged<String?> onChanged;
  final String? Function(String?)? validator;

  const TharavaduDropdownField({
    super.key,
    required this.labelText,
    required this.hintText,
    this.prefixIcon = Icons.home,
    required this.tharavaduList,
    this.selectedId,
    required this.onChanged,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final seenIds = <String>{};
    final uniqueList = tharavaduList.where((t) {
      final id = t['id']?.toString() ?? '';
      return id.isNotEmpty && seenIds.add(id);
    }).toList();

    final safeId =
        uniqueList.any((t) => t['id']?.toString() == selectedId) ? selectedId : null;

    return DropdownButtonFormField<String>(
      key: ValueKey('th_\${labelText}_\${safeId ?? "none"}_\${uniqueList.length}'),
      initialValue: safeId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: labelText,
        prefixIcon: Icon(prefixIcon),
      ),
      hint: Row(
        children: [
          Expanded(
            child: Text(
              hintText,
              style: const TextStyle(fontSize: 14),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      items: uniqueList.map((item) {
        return DropdownMenuItem<String>(
          value: item['id'].toString(),
          child: Text(
            FamilyCategoryHelper.formatTharavaduName(item),
            style: const TextStyle(fontSize: 14.5),
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(),
      onChanged: onChanged,
      validator: validator,
    );
  }
}

