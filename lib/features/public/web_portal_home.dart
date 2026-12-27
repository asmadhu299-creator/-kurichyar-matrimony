import 'package:flutter/material.dart';
import '../../core/utils/mock_data.dart';
import 'widgets/landing_header.dart';
import 'widgets/landing_sections.dart';
import 'widgets/portal_install_card.dart';
import 'widgets/inline_site_ads_feed.dart';

class WebPortalHome extends StatelessWidget {
  const WebPortalHome({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: MockData(),
        builder: (context, _) => Scaffold(
          backgroundColor: const Color(0xFFF7F3EA),
          appBar: const LandingHeader(),
          body: SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: const [
                      LandingIntro(),
                      SizedBox(height: 24),
                      PortalInstallCard(),
                      SizedBox(height: 24),
                      InlineSiteAdsFeed(),
                      SizedBox(height: 24),
                      EditorialHighlights(),
                      SizedBox(height: 24),
                      CompatibilitySection(),
                      SizedBox(height: 32),
                      LandingFooter(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
