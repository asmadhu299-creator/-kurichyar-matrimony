import 'package:flutter/material.dart';

/// Central Design System for Kurichiyar Matrimony Registration
/// Extracted directly from brand logo ('KM' Monogram & Deep Royal/Navy Tones)
class RegistrationTheme {
  // --- BRAND LOGO COLORS ---
  /// Deep Midnight Navy extracted from logo backdrop
  static const Color primaryNavy = Color(0xFF0A1128);

  /// Rich Navy for primary elements & surfaces
  static const Color brandNavy = Color(0xFF0F1E36);

  /// Classic Royal Navy for buttons and branding
  static const Color royalNavy = Color(0xFF000080);

  /// Slate Navy for secondary elements
  static const Color navyLight = Color(0xFF1E293B);

  /// Regal Gold extracted from 'KM' monogram crest
  static const Color goldPrimary = Color(0xFFFFD700);

  /// Warm metallic gold accent
  static const Color goldAccent = Color(0xFFD4AF37);

  /// Amber Gold for active highlights
  static const Color goldWarm = Color(0xFFF59E0B);

  /// Soft gold tint for subtle backgrounds
  static const Color goldLight = Color(0xFFFEF3C7);

  /// Extremely subtle gold surface
  static const Color goldSurface = Color(0xFFFFFBEB);

  // --- MODERN NEUTRAL SURFACES (Gen-Z / 2K Style) ---
  /// Soft clean neutral canvas background (replaces outdated plain white)
  static const Color canvasBackground = Color(0xFFF8FAFC);

  /// Clean floating card background
  static const Color cardSurface = Colors.white;

  /// Input field background fill
  static const Color inputFill = Color(0xFFF8FAFC);

  /// Hairline modern card border (replaces heavy dark borders)
  static const Color cardBorder = Color(0xFFE2E8F0);

  /// Subtle input field border
  static const Color inputBorder = Color(0xFFE2E8F0);

  /// Active focused border in deep navy
  static const Color inputFocusedBorder = Color(0xFF0A1128);

  // --- HIGH-CONTRAST TYPOGRAPHY TOKENS ---
  /// Headings and primary text (crisp dark slate)
  static const Color textPrimary = Color(0xFF0F172A);

  /// Dark text token alias for compatibility
  static const Color textDark = textPrimary;

  /// Form labels and body text (high readability)
  static const Color textSecondary = Color(0xFF334155);

  /// Helper text and subtitles
  static const Color textMuted = Color(0xFF64748B);

  /// 100% Crisp white text over dark buttons/backgrounds
  static const Color textOnNavy = Colors.white;

  /// High-contrast deep navy text over gold accents
  static const Color textOnGold = Color(0xFF0A1128);

  // --- GRADIENTS ---
  /// Deep logo navy button gradient
  static const LinearGradient navyGradient = LinearGradient(
    colors: [Color(0xFF0A1128), Color(0xFF162447)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Logo gold accent gradient
  static const LinearGradient goldGradient = LinearGradient(
    colors: [Color(0xFFFFD700), Color(0xFFD4AF37)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Card decorative brand ribbon gradient
  static const LinearGradient cardHeaderGradient = LinearGradient(
    colors: [Color(0xFF0A1128), Color(0xFF1A365D), Color(0xFFFFD700)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  // --- SHADOWS ---
  /// Modern floating ambient shadow
  static List<BoxShadow> get floatingCardShadow => [
        BoxShadow(
          color: primaryNavy.withValues(alpha: 0.06),
          blurRadius: 20,
          spreadRadius: 0,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: primaryNavy.withValues(alpha: 0.03),
          blurRadius: 6,
          spreadRadius: 0,
          offset: const Offset(0, 2),
        ),
      ];

  /// Elevated button glow shadow
  static List<BoxShadow> get buttonGlowShadow => [
        BoxShadow(
          color: primaryNavy.withValues(alpha: 0.28),
          blurRadius: 14,
          spreadRadius: 0,
          offset: const Offset(0, 5),
        ),
      ];

  // --- RADII ---
  static final BorderRadius cardRadius = BorderRadius.circular(22);
  static final BorderRadius inputRadius = BorderRadius.circular(14);
  static final BorderRadius buttonRadius = BorderRadius.circular(16);
  static final BorderRadius pillRadius = BorderRadius.circular(100);

  // --- THEMEDATA FOR REGISTRATION WIZARD ---
  /// Generates a cohesive ThemeData ensuring all form fields, inputs, dropdowns,
  /// chips, and checkboxes inherit the modern Gen-Z style and brand colors.
  static ThemeData theme(BuildContext context) {
    final base = Theme.of(context);
    return base.copyWith(
      scaffoldBackgroundColor: canvasBackground,
      colorScheme: base.colorScheme.copyWith(
        primary: primaryNavy,
        secondary: goldPrimary,
        surface: cardSurface,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        labelStyle: const TextStyle(
          color: textSecondary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: const TextStyle(
          color: primaryNavy,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: const TextStyle(
          color: Color(0xFF94A3B8),
          fontSize: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: const BorderSide(color: inputBorder, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: const BorderSide(color: inputBorder, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: const BorderSide(color: inputFocusedBorder, width: 2.0),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: const BorderSide(color: Color(0xFFDC2626), width: 2.0),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        checkColor: WidgetStateProperty.all(Colors.white),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return primaryNavy;
          }
          return Colors.white;
        }),
        side: const BorderSide(color: Color(0xFF94A3B8), width: 1.5),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return primaryNavy;
          }
          return const Color(0xFF94A3B8);
        }),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: const Color(0xFFF1F5F9),
        selectedColor: primaryNavy,
        secondarySelectedColor: primaryNavy,
        labelStyle: const TextStyle(
          color: textPrimary,
          fontWeight: FontWeight.w500,
          fontSize: 13,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      sliderTheme: base.sliderTheme.copyWith(
        activeTrackColor: goldPrimary,
        inactiveTrackColor: const Color(0xFFE2E8F0),
        thumbColor: primaryNavy,
        overlayColor: primaryNavy.withValues(alpha: 0.12),
        valueIndicatorColor: primaryNavy,
        rangeThumbShape: const RoundRangeSliderThumbShape(
          enabledThumbRadius: 10,
          elevation: 3,
        ),
        rangeTrackShape: const RoundedRectRangeSliderTrackShape(),
        valueIndicatorTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return goldPrimary;
          }
          return const Color(0xFF94A3B8);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return primaryNavy;
          }
          return const Color(0xFFE2E8F0);
        }),
      ),
    );
  }
}
