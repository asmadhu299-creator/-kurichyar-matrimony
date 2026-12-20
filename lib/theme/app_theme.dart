import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum VerifiedThemeTier { neutral, gold, diamond, platinum }

class AppThemeTokens {
  AppThemeTokens._();

  static const spacing4 = 4.0;
  static const spacing8 = 8.0;
  static const spacing12 = 12.0;
  static const spacing16 = 16.0;
  static const spacing24 = 24.0;
  static const spacing32 = 32.0;

  static const radiusSmall = 8.0;
  static const radiusMedium = 14.0;
  static const radiusLarge = 22.0;
  static const radiusPill = 999.0;
  static const cardElevation = 1.0;
  static const raisedElevation = 3.0;
  static const transitionDuration = Duration(milliseconds: 360);

  static const ivory = Color(0xFFF7F5F0);
  static const charcoal = Color(0xFF20252B);
  static const slate = Color(0xFF66717D);
  static const skeleton = Color(0xFFE7E4DE);
  static const skeletonHighlight = Color(0xFFF4F1EB);

  static const navy = Color(0xFF102A43);
  static const sapphireTeal = Color(0xFF087E83);
  static const champagne = Color(0xFFD9BD78);
  static const deepMaroon = Color(0xFF5A2033);
  static const emerald = Color(0xFF165343);
  static const obsidian = Color(0xFF171B19);
  static const burnishedGold = Color(0xFFB58A46);
}

class AppThemePalette {
  const AppThemePalette({
    required this.primary,
    required this.secondary,
    required this.surface,
    required this.onSurface,
    required this.muted,
  });

  final Color primary;
  final Color secondary;
  final Color surface;
  final Color onSurface;
  final Color muted;

  static AppThemePalette forTier(VerifiedThemeTier tier) => switch (tier) {
        VerifiedThemeTier.gold => const AppThemePalette(
            primary: AppThemeTokens.navy,
            secondary: AppThemeTokens.sapphireTeal,
            surface: Color(0xFFF2F7F8),
            onSurface: AppThemeTokens.navy,
            muted: Color(0xFF607583),
          ),
        VerifiedThemeTier.diamond => const AppThemePalette(
            primary: AppThemeTokens.deepMaroon,
            secondary: AppThemeTokens.champagne,
            surface: Color(0xFFFBF6EE),
            onSurface: AppThemeTokens.deepMaroon,
            muted: Color(0xFF796B65),
          ),
        VerifiedThemeTier.platinum => const AppThemePalette(
            primary: AppThemeTokens.obsidian,
            secondary: AppThemeTokens.burnishedGold,
            surface: Color(0xFFF1F4F1),
            onSurface: AppThemeTokens.obsidian,
            muted: Color(0xFF65726B),
          ),
        VerifiedThemeTier.neutral => const AppThemePalette(
            primary: AppThemeTokens.charcoal,
            secondary: AppThemeTokens.slate,
            surface: AppThemeTokens.ivory,
            onSurface: AppThemeTokens.charcoal,
            muted: AppThemeTokens.slate,
          ),
      };
}

ThemeData buildAppTheme({VerifiedThemeTier tier = VerifiedThemeTier.neutral}) {
  final palette = AppThemePalette.forTier(tier);
  const fallbackFonts = ['Noto Sans Malayalam', 'Manjari', 'Roboto', 'sans-serif'];
  final base = ThemeData.light(useMaterial3: true);

  return base.copyWith(
    scaffoldBackgroundColor: palette.surface,
    colorScheme: ColorScheme.fromSeed(
      seedColor: palette.primary,
      primary: palette.primary,
      secondary: palette.secondary,
      surface: palette.surface,
      onSurface: palette.onSurface,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.primary,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: palette.surface,
      elevation: AppThemeTokens.cardElevation,
      margin: const EdgeInsets.all(AppThemeTokens.spacing8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppThemeTokens.radiusMedium),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: palette.primary,
        foregroundColor: Colors.white,
        elevation: AppThemeTokens.raisedElevation,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(
          horizontal: AppThemeTokens.spacing16,
          vertical: AppThemeTokens.spacing12,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppThemeTokens.radiusMedium),
        ),
      ),
    ),
    textTheme: GoogleFonts.notoSansMalayalamTextTheme(base.textTheme).apply(
      fontFamilyFallback: fallbackFonts,
      bodyColor: palette.onSurface,
      displayColor: palette.onSurface,
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: palette.surface,
      selectedItemColor: palette.primary,
      unselectedItemColor: palette.muted,
      type: BottomNavigationBarType.fixed,
      elevation: 8,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppThemeTokens.radiusMedium),
      ),
    ),
    extensions: const <ThemeExtension<dynamic>>[],
  );
}
