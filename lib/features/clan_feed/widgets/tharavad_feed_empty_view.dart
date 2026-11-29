import 'package:flutter/material.dart';

/// Empty state widget displayed when no database feed posts exist.
class TharavadFeedEmptyView extends StatelessWidget {
  const TharavadFeedEmptyView({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.feed_outlined, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            const Text(
              'നിലവിൽ വിവരങ്ങൾ ലഭ്യമല്ല',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'പുതിയ പോസ്റ്റുകൾ പങ്കുവെക്കാൻ താഴെയുള്ള ബട്ടൺ ഉപയോഗിക്കുക.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
