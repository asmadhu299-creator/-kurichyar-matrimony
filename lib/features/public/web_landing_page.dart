import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/utils/mock_data.dart';
import '../../core/widgets/logo_widget.dart';
import 'models/public_site_config.dart';
import 'widgets/web_landing_install_buttons.dart';
import 'widgets/web_landing_promo_card.dart';

/// Minimal Flutter Web (`kIsWeb`) landing page showing ONLY logo, registration CTA,
/// live app install links, live YouTube promo, and the 57-tharavadu Moiety Checker.
class WebLandingPage extends StatelessWidget {
  const WebLandingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MockData(),
      builder: (context, _) => Scaffold(
        backgroundColor: const Color(0xFF000B4F),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: StreamBuilder<PublicSiteConfig>(
                  stream: PublicSiteConfig.watch(),
                  builder: (context, snap) {
                    final cfg = snap.data ?? const PublicSiteConfig();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _langRow(context),
                        const SizedBox(height: 12),
                        const Center(child: LogoWidget(width: 96, height: 96)),
                        const SizedBox(height: 16),
                        Text(AppStrings.of(context, 'appTitle'), textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text(AppStrings.of(context, 'webLandingSubtitle'), textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70, fontSize: 13.5)),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: () => Navigator.pushNamed(context, '/registration_type_selection'),
                          icon: const Icon(Icons.person_add_alt_1_rounded),
                          label: Text(AppStrings.of(context, 'webRegisterOnlyCta'), maxLines: 1, overflow: TextOverflow.ellipsis),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFFD700), foregroundColor: const Color(0xFF000B4F),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.pushNamed(context, '/moiety_checker'),
                          icon: const Icon(Icons.favorite_outline_rounded),
                          label: Text(AppStrings.of(context, 'openMoietyChecker'), maxLines: 1, overflow: TextOverflow.ellipsis),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.amberAccent,
                            side: const BorderSide(color: Colors.amberAccent),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                        const SizedBox(height: 20),
                        WebLandingInstallButtons(config: cfg),
                        const SizedBox(height: 20),
                        WebLandingPromoCard(config: cfg),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _langRow(BuildContext context) {
    final current = MockData().appLocale.languageCode;
    return Wrap(
      alignment: WrapAlignment.center, spacing: 8,
      children: [
        for (final entry in [
          ('en', AppStrings.of(context, 'langEnglish')),
          ('ml', AppStrings.of(context, 'langMalayalam')),
          ('hi', AppStrings.of(context, 'langHindi')),
        ])
          ChoiceChip(
            label: Text(entry.$2, style: const TextStyle(fontSize: 11.5)),
            selected: current == entry.$1,
            onSelected: (_) => MockData().setLocale(Locale(entry.$1)),
          ),
      ],
    );
  }
}
