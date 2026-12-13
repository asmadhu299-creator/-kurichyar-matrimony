import 'package:flutter/material.dart';

/// Displays an admin/sponsored ad card loaded from Firestore `admin_custom_ads`.
class PublicAdPosterCard extends StatelessWidget {
  final String imageUrl;
  final String title;
  final String subtitle;

  const PublicAdPosterCard({
    super.key,
    required this.imageUrl,
    required this.title,
    this.subtitle = '',
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl.startsWith('http');
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasImage)
            Image.network(
              imageUrl,
              height: 190,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.isNotEmpty ? title : 'അറിയിപ്പ്',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Colors.black87,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.campaign_outlined, color: Color(0xFF1E3A8A)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
