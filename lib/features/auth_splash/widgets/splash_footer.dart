import 'package:flutter/material.dart';

/// Bottom spinner and tagline displayed on SplashScreen.
class SplashFooter extends StatelessWidget {
  final bool isTextAnimate;

  const SplashFooter({super.key, required this.isTextAnimate});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 70,
      left: 0,
      right: 0,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 1500),
        opacity: isTextAnimate ? 1 : 0,
        child: Column(
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD4AF37)),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'TRUSTED COMMUNITY NETWORK',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.35),
                fontSize: 11,
                fontWeight: FontWeight.w400,
                letterSpacing: 2.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
