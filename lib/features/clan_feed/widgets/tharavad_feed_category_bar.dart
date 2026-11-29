import 'package:flutter/material.dart';
import 'tharavad_feed_options.dart';

/// Horizontal category filter ribbon for TharavadFeedScreen.
class TharavadFeedCategoryBar extends StatelessWidget {
  final String? selectedCategory;
  final void Function(String type, String title) onSelect;

  const TharavadFeedCategoryBar({
    super.key,
    required this.selectedCategory,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 92,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        itemCount: tharavadFeedOptions.length,
        itemBuilder: (_, i) {
          final item = tharavadFeedOptions[i];
          final type = item['type'] as String;
          final title = item['title'] as String;
          final selected = selectedCategory == type;
          return GestureDetector(
            onTap: () => onSelect(type, title),
            child: Container(
              width: 88,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: selected ? Colors.indigo.shade50 : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? Colors.indigo : Colors.indigo.shade100,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(item['icon'] as IconData, color: Colors.indigo),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 10),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
