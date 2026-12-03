import 'package:flutter/material.dart';

/// Lightweight custom photo/image card using local Kerala heritage/celebration assets
/// for instant rendering with zero network delay.
class MoietyPhotoCard extends StatelessWidget {
  final bool isMatch;

  const MoietyPhotoCard({super.key, required this.isMatch});

  @override
  Widget build(BuildContext context) {
    final assetPath = isMatch
        ? 'assets/images/kerala_match_celebration.jpg'
        : 'assets/images/kerala_tharavadu_heritage.jpg';

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      height: 160,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              assetPath,
              fit: BoxFit.cover,
              errorBuilder: (ctx, err, stack) => Container(
                color: isMatch ? Colors.green.shade100 : Colors.red.shade100,
                child: Icon(
                  isMatch ? Icons.favorite_rounded : Icons.block_rounded,
                  size: 48,
                  color: isMatch ? Colors.green : Colors.red,
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.65),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 10,
              left: 14,
              right: 14,
              child: Text(
                isMatch
                    ? '✨ മംഗളകരമായ വിവാഹ പൊരുത്തം (Blessed Match)'
                    : '⚠️ ആചാരപ്രകാരമുള്ള ഗോത്ര നിയന്ത്രണം (Traditional Restriction)',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  shadows: [
                    Shadow(
                      color: Colors.black54,
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
