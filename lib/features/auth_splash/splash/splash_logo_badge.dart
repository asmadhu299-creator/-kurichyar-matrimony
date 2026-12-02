import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/widgets/logo_widget.dart';

class SplashLogoBadge extends StatelessWidget {
  final bool animate;
  const SplashLogoBadge({super.key, required this.animate});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: animate ? 1.0 : 0.0),
      duration: const Duration(milliseconds: 1800),
      curve: Curves.easeOutBack,
      builder: (context, value, child) {
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0015)
            ..rotateY((1 - value) * math.pi * 2)
            ..scaleByDouble(value, value, value, 1.0),
          child: child,
        );
      },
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
    );
  }
}
