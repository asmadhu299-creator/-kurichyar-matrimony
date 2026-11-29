import 'package:flutter/material.dart';
import '../services/registration_localizer.dart';

/// Modular role suggestions and custom job typing box widget for Step 4.
class JobRoleSelectionWidget extends StatelessWidget {
  final String? careerSector;
  final TextEditingController careerDetailController;
  final ValueChanged<String> onRoleSelected;
  final VoidCallback onChanged;

  const JobRoleSelectionWidget({
    super.key,
    required this.careerSector,
    required this.careerDetailController,
    required this.onRoleSelected,
    required this.onChanged,
  });

  List<String> _getRoleSuggestions(String sector) {
    final s = sector.trim();
    if (s == 'Government Job') {
      return [
        'Government Teacher',
        'Police / Defense',
        'Govt Medical / Doctor',
        'Govt Engineer',
        'Clerk / Admin',
      ];
    }
    if (s == 'Private Job' || s == 'Private') {
      return [
        'IT / Software Engineer',
        'Private Teacher',
        'Nurse / Healthcare',
        'Manager / Executive',
      ];
    }
    if (s == 'Business') {
      return [
        'Retail Shop / Store',
        'Contractor / Construction',
        'E-Commerce Business',
      ];
    }
    if (s == 'Agriculture / Farming' || s == 'Agriculture') {
      return [
        'Plantation Owner',
        'Organic Farming',
        'Dairy Farming',
      ];
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final sector = careerSector ?? '';
    final roles = _getRoleSuggestions(sector);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (roles.isNotEmpty) ...[
          Text(
            RegistrationLocalizer.selectRoleOption(context),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF000080)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: roles.map((role) {
              final localizedRole = RegistrationLocalizer.getOptionLabel(role, context);
              return ActionChip(
                label: Text(localizedRole),
                backgroundColor: const Color(0xFFEFF6FF),
                side: const BorderSide(color: Color(0xFFBFDBFE)),
                onPressed: () => onRoleSelected(localizedRole),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
        ],

        // ALWAYS-PRESENT Custom Job Typing Box ("അടിക്കാൻ ഒരു കള്ളി")
        TextFormField(
          controller: careerDetailController,
          decoration: InputDecoration(
            labelText: RegistrationLocalizer.specificJobDetailsLabel(context),
            hintText: RegistrationLocalizer.specificJobDetailsHint(context),
            border: const OutlineInputBorder(),
            filled: true,
            fillColor: Colors.grey.shade50,
            prefixIcon: const Icon(Icons.work_outline, color: Color(0xFF000080)),
          ),
          onChanged: (_) => onChanged(),
        ),
      ],
    );
  }
}
