import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';

/// Header card for the children list in Family Registration
class FamilyChildrenHeader extends StatelessWidget {
  final VoidCallback onAddChild;

  const FamilyChildrenHeader({
    super.key,
    required this.onAddChild,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: RegistrationTheme.cardBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Row(
              children: [
                Icon(Icons.child_care_rounded,
                    color: RegistrationTheme.primaryNavy, size: 22),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'കുട്ടികളുടെ വിവരങ്ങൾ (Children)',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: RegistrationTheme.primaryNavy,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text(
              '+ Add Child',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: RegistrationTheme.primaryNavy,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: onAddChild,
          ),
        ],
      ),
    );
  }
}

