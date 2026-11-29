import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/widgets/logo_widget.dart';

/// Animated 3D emblem and gold brand title displayed on SplashScreen.
class SplashLogoContent extends StatelessWidget {
  final bool isLogoAnimate;
  final bool isTextAnimate;

  const SplashLogoContent({
    super.key,
    required this.isLogoAnimate,
    required this.isTextAnimate,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: isLogoAnimate ? 1.0 : 0.0),
            duration: const Duration(milliseconds: 1800),
            curve: Curves.easeOutBack,
            builder: (_, value, child) => Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0015)
                ..rotateY((1 - value) * math.pi * 2)
                ..scaleByDouble(value, value, value, 1.0),
              child: child,
            ),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFFD700).withValues(alpha: 0.25),
                    blurRadius: 50,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const LogoWidget(width: 95, height: 95),
            ),
          ),
          const SizedBox(height: 45),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 1200),
            opacity: isTextAnimate ? 1 : 0,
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
          ),
        ],
      ),
    );
  }
}
