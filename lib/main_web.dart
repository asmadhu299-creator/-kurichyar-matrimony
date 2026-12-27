import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import 'core/localization/app_strings.dart';
import 'core/utils/mock_data.dart';
import 'features/moiety_checker/checker_screen.dart';
import 'features/public/public_download_page.dart';
import 'features/public/web_portal_home.dart';
import 'features/registration/registration_type_selection_screen.dart';
import 'features/registration/registration_wizard.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = true;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    debugPrint('Firebase web init note: $e');
  }
  await MockData().initLocale();
  runApp(const KurichiyarWebPortalApp());
}

/// Minimal Flutter Web entrypoint reusing ONLY the 4 existing components:
/// LogoWidget, MoietyCheckerScreen, Registration screens, and APK installer.
class KurichiyarWebPortalApp extends StatelessWidget {
  const KurichiyarWebPortalApp({super.key});

  @override
  Widget build(BuildContext context) {
    final baseTheme = ThemeData(
      useMaterial3: true,
      colorSchemeSeed: const Color(0xFF000B4F),
      scaffoldBackgroundColor: const Color(0xFF000B4F),
    );
    final malayalamTheme = baseTheme.copyWith(
      textTheme: GoogleFonts.notoSansMalayalamTextTheme(baseTheme.textTheme),
      primaryTextTheme:
          GoogleFonts.notoSansMalayalamTextTheme(baseTheme.primaryTextTheme),
    );

    return ListenableBuilder(
      listenable: MockData(),
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        onGenerateTitle: (ctx) => AppStrings.of(ctx, 'appTitle'),
        locale: MockData().appLocale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: malayalamTheme,
        initialRoute: '/',
        routes: {
          '/': (_) => const WebPortalHome(),
          '/moiety_checker': (_) => const MoietyCheckerScreen(isGuest: true),
          '/registration_type_selection': (_) =>
              const RegistrationTypeSelectionScreen(),
          '/register': (_) => const RegistrationWizard(),
          '/download': (_) => const PublicDownloadPage(),
        },
        onUnknownRoute: (_) =>
            MaterialPageRoute(builder: (_) => const WebPortalHome()),
      ),
    );
  }
}
