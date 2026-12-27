import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/widgets/logo_widget.dart';
import '../../moiety_checker/checker_widget.dart';
import 'landing_header.dart';

class LandingIntro extends StatelessWidget {
  const LandingIntro({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(34),
        decoration: BoxDecoration(color: LandingHeader.navy, borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          const LogoWidget(width: 76, height: 76),
          const SizedBox(width: 24),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('കുറിച്യർ മാട്രിമോണി', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(AppStrings.of(context, 'webLandingSubtitle'), style: const TextStyle(color: Colors.white70, fontSize: 16)),
          ])),
        ]),
      );
}

class EditorialHighlights extends StatelessWidget {
  const EditorialHighlights({super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cards = [
          _EditorialCard(title: AppStrings.of(context, 'dailyProverbTitle'), body: MockData().dailyProverb, icon: Icons.format_quote_rounded),
          _EditorialCard(title: AppStrings.of(context, 'communityNewsTitle'), body: AppStrings.of(context, 'communityNewsBody'), icon: Icons.campaign_outlined),
        ];
        final width = box.maxWidth < 700 ? box.maxWidth : (box.maxWidth - 18) / 2;
        return Wrap(spacing: 18, runSpacing: 18, children: cards.map((card) => SizedBox(width: width, child: card)).toList());
      });
}

class _EditorialCard extends StatelessWidget {
  final String title, body;
  final IconData icon;
  const _EditorialCard({required this.title, required this.body, required this.icon});
  @override
  Widget build(BuildContext context) => Card(
        color: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFE5DCCB))),
        child: Padding(padding: const EdgeInsets.all(22), child: Row(children: [
          Icon(icon, color: const Color(0xFF9B742E), size: 30), const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: LandingHeader.navy, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 7), Text(body, style: const TextStyle(color: Color(0xFF39485A), height: 1.5)),
          ])),
        ])),
      );
}

class CompatibilitySection extends StatelessWidget {
  const CompatibilitySection({super.key});
  @override
  Widget build(BuildContext context) => Card(
        color: Colors.white, elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE5DCCB))),
        child: Padding(padding: const EdgeInsets.all(22), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(AppStrings.of(context, 'checkerTitle'), style: const TextStyle(color: LandingHeader.navy, fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 18), const CheckerWidget(isGuest: true),
        ])),
      );
}

class LandingFooter extends StatelessWidget {
  const LandingFooter({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(22), decoration: BoxDecoration(color: LandingHeader.navy, borderRadius: BorderRadius.circular(16)),
        child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 20, runSpacing: 12, children: const [
          Row(mainAxisSize: MainAxisSize.min, children: [LogoWidget(width: 40, height: 40), SizedBox(width: 10), Text('KRM', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))]),
          _ContactLink(label: 'പിന്തുണ: +91 81290 57934', uri: 'tel:+918129057934'),
          _ContactLink(label: 'kurichar8@gmail.com', uri: 'mailto:kurichar8@gmail.com'),
        ]),
      );
}

class _ContactLink extends StatelessWidget {
  final String label, uri;
  const _ContactLink({required this.label, required this.uri});
  @override
  Widget build(BuildContext context) => InkWell(onTap: () => launchUrl(Uri.parse(uri)), child: Text(label, style: const TextStyle(color: Color(0xFFF0D69C))));
}
