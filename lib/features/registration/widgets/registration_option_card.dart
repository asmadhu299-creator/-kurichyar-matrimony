import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Reusable card widget for presenting an official registration option
class RegistrationOptionCard extends StatelessWidget {
  final String tag;
  final Color tagColor;
  final Color tagBgColor;
  final IconData icon;
  final Gradient iconGradient;
  final String titleMalayalam;
  final String titleEnglish;
  final String description;
  final List<String> features;
  final String actionText;
  final Color borderColor;
  final VoidCallback onTap;

  const RegistrationOptionCard({
    super.key,
    required this.tag,
    required this.tagColor,
    required this.tagBgColor,
    required this.icon,
    required this.iconGradient,
    required this.titleMalayalam,
    required this.titleEnglish,
    required this.description,
    required this.features,
    required this.actionText,
    required this.borderColor,
    required this.onTap,
  });

  static TextStyle font({
    required double fontSize,
    FontWeight fontWeight = FontWeight.normal,
    Color? color,
    double height = 1.4,
  }) {
    return GoogleFonts.notoSansMalayalam(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    ).copyWith(
      fontFamilyFallback: const [
        'Noto Sans Malayalam',
        'Manjari',
        'Roboto',
        'sans-serif',
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row: Icon + Badge + Arrow
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: iconGradient,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: tagBgColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          tag,
                          style: font(
                            color: tagColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        titleMalayalam,
                        style: font(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: Color(0xFF94A3B8),
                ),
              ],
            ),
            if (titleEnglish.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                titleEnglish,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                  letterSpacing: 0.1,
                ),
              ),
            ],
            const SizedBox(height: 6),

            // Short Description
            Text(
              description,
              style: font(
                fontSize: 12.5,
                color: const Color(0xFF334155),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 10),

            // Features bullets
            ...features.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 4.5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2.0),
                      child: Icon(
                        Icons.check_circle_outline,
                        size: 14,
                        color: tagColor,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        f,
                        style: font(
                          fontSize: 12,
                          color: const Color(0xFF475569),
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Action Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: tagColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 11.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  actionText,
                  style: font(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    height: 1.25,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

