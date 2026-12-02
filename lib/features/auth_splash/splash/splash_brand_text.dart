import 'package:flutter/material.dart';

class SplashBrandText extends StatelessWidget {
  final bool visible;
  const SplashBrandText({super.key, required this.visible});

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 1200),
      opacity: visible ? 1 : 0,
      curve: Curves.easeIn,
      child: Column(
        children: [
          ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              colors: [
                Color(0xFFFBF5B7),
                Color(0xFFD4AF37),
                Color(0xFFFFD700),
                Color(0xFFD4AF37),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ).createShader(bounds),
            child: const Text(
              'KURICHIYAR MATRIMONY',
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w900,
                letterSpacing: 4.5,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Preserving Heritage, Connecting Souls',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 15,
              fontWeight: FontWeight.w300,
              letterSpacing: 1.2,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}
