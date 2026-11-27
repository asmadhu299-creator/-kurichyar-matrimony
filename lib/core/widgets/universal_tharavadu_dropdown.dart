import 'package:flutter/material.dart';
import '../../features/clan_feed/tharavadu_list.dart';

class UniversalTharavaduDropdown extends StatelessWidget {
  final String label;
  final String? selectedValue;
  final ValueChanged<String?> onChanged;
  final String? Function(String?)? validator;
  final Widget? prefixIcon;
  final String? hintText;
  final bool? isBandhu; // null for all, true for bandhu, false for panthi

  const UniversalTharavaduDropdown({
    super.key,
    required this.label,
    required this.selectedValue,
    required this.onChanged,
    this.validator,
    this.prefixIcon,
    this.hintText,
    this.isBandhu,
  });

  @override
  Widget build(BuildContext context) {
    final stream = isBandhu == null
        ? TharavaduService.staticLiveNamesStream
        : (isBandhu!
            ? TharavaduService.staticLiveBandhuNamesStream
            : TharavaduService.staticLivePanthiNamesStream);
    final initialList = isBandhu == null
        ? TharavaduService.tharavaduNames
        : (isBandhu!
            ? TharavaduService.bandhuNames
            : TharavaduService.panthiNames);

    return StreamBuilder<List<String>>(
      initialData: initialList,
      stream: stream,
      builder: (context, snapshot) {
        final list = snapshot.data ?? initialList;

        if (list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 8.0),
            child: LinearProgressIndicator(),
          );
        }

        // Deduplicate to prevent duplicate value assertions
        final seen = <String>{};
        final sanitizedList = list.where((item) => item.isNotEmpty && seen.add(item)).toList();

        // Exact match check on authoritative compound names (no substring or startsWith truncation)
        String? validSelection;
        if (selectedValue != null && selectedValue!.trim().isNotEmpty) {
          final clean = selectedValue!.trim();
          if (sanitizedList.contains(clean)) {
            validSelection = clean;
          } else {
            final clan = TharavaduService.getClanByName(clean);
            if (clan != null && sanitizedList.contains(clan.displayLabel)) {
              validSelection = clan.displayLabel;
            } else {
              validSelection = sanitizedList.cast<String?>().firstWhere(
                (item) => item?.trim().toLowerCase() == clean.toLowerCase(),
                orElse: () => null,
              );
            }
          }
        }

        // Dynamic Key forces FormFieldState to reinitialize when the selection or list changes,
        // completely preventing "Assertion failed: There should be exactly one item with value"
        return DropdownButtonFormField<String>(
          key: ValueKey('universal_tharavadu_${validSelection ?? "none"}_${sanitizedList.length}_${sanitizedList.hashCode}'),
          initialValue: validSelection,
          isExpanded: true,
          hint: hintText != null ? Text(hintText!) : null,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            prefixIcon: prefixIcon,
          ),
          items: sanitizedList.map((item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Text(
                item,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: onChanged,
          validator: validator,
        );
      },
    );
  }
}
