import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/providers/app_config_provider.dart';

ThemeData buildKurichiyarAppTheme(AppConfigProvider appConfig) {
  const fontFallback = ['Noto Sans Malayalam', 'Manjari', 'Roboto', 'sans-serif'];
  return ThemeData(
    scaffoldBackgroundColor: const Color(0xFFFFFFFF),
    fontFamilyFallback: fontFallback,
    colorScheme: ColorScheme.fromSeed(
      seedColor: appConfig.primaryColor,
      primary: appConfig.primaryColor,
      secondary: appConfig.accentColor,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: appConfig.primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: appConfig.primaryColor,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
    ),
    textTheme: GoogleFonts.notoSansMalayalamTextTheme(ThemeData.light().textTheme)
        .apply(
          fontFamilyFallback: fontFallback,
          bodyColor: const Color(0xFF333333),
          displayColor: const Color(0xFF333333),
        ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: Color(0xFF000080),
      unselectedItemColor: Color(0xFF718096),
      selectedLabelStyle: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: -0.2,
        height: 1.3,
      ),
      unselectedLabelStyle: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.2,
        height: 1.3,
      ),
      showSelectedLabels: true,
      showUnselectedLabels: true,
      type: BottomNavigationBarType.fixed,
      elevation: 8,
    ),
    useMaterial3: true,
  );
}
