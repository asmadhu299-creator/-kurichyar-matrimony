import 'package:flutter/material.dart';
import 'public_hub_hero_section.dart';

class PublicHubLoginBar extends StatelessWidget {
  const PublicHubLoginBar({super.key});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => handlePublicHubRegisterTap(context),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1E3A8A),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'രജിസ്റ്റർ ചെയ്യുക / Login',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
            ),
            Icon(Icons.arrow_forward_ios, color: Colors.white70, size: 14),
          ],
        ),
      ),
    );
  }
}
