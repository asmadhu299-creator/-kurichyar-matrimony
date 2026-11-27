import 'package:flutter/material.dart';

/// Banner displayed when a wife's registration is successfully linked to her husband's tree
class LinkedHusbandBanner extends StatelessWidget {
  final Map<String, dynamic>? matchedHusbandData;
  final String fallbackHusbandName;
  final VoidCallback onUnlink;

  const LinkedHusbandBanner({
    super.key,
    required this.matchedHusbandData,
    required this.fallbackHusbandName,
    required this.onUnlink,
  });

  @override
  Widget build(BuildContext context) {
    final husbandName =
        matchedHusbandData?['full_name'] ?? fallbackHusbandName;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified_rounded,
              color: Color(0xFF059669), size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ഭർത്താവിന്റെ പ്രൊഫൈലുമായി ബന്ധിപ്പിച്ചു',
                  style: TextStyle(
                    color: Color(0xFF065F46),
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'ഭർത്താവ്: $husbandName',
                  style: const TextStyle(
                    color: Color(0xFF047857),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onUnlink,
            child: const Text(
              'മാറ്റുക',
              style: TextStyle(
                color: Colors.red,
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

