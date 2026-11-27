import 'package:flutter/material.dart';

/// Header title row with decorative heart icon for HusbandMatchDialog
class HusbandMatchHeader extends StatelessWidget {
  const HusbandMatchHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.green.shade100,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.favorite, color: Colors.green, size: 24),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            'കുടുംബാംഗത്തെ കണ്ടെത്തി!',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF000080),
            ),
          ),
        ),
      ],
    );
  }
}

