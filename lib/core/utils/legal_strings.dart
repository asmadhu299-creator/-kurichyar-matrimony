import 'package:flutter/material.dart';
import '../localization/app_lang.dart';
import '../localization/app_strings.dart';
import '../services/legal_service.dart';
import 'legal_strings_en.dart';
import 'legal_strings_hi.dart';
import 'legal_strings_ml.dart';

export 'legal_strings_en.dart';
export 'legal_strings_hi.dart';
export 'legal_strings_ml.dart';

// Backward-compatible pure Malayalam constants for existing callers.
const kTcMenuLabel = kLegalTcTitleMl;
const kTcSections = kTcSectionsMl;
const kPrivacyMenuLabel = kLegalPrivacyTitleMl;
const kPrivacySections = kPrivacySectionsMl;
const kRefundMenuLabel = kLegalRefundTitleMl;
const kRefundSections = kRefundSectionsMl;
const kGrievanceMenuLabel = kLegalGrievanceTitleMl;
const kGrievanceDescription = kLegalGrievanceDescMl;

class LegalSection {
  final String heading;
  final String body;
  const LegalSection({required this.heading, required this.body});
}

String legalDocTitle(BuildContext context, String documentType) {
  final lang = resolveAppLang(context);
  return switch (documentType) {
    'privacy' => switch (lang) { AppLang.ml => kLegalPrivacyTitleMl, AppLang.hi => kLegalPrivacyTitleHi, AppLang.en => kLegalPrivacyTitleEn },
    'refund' => switch (lang) { AppLang.ml => kLegalRefundTitleMl, AppLang.hi => kLegalRefundTitleHi, AppLang.en => kLegalRefundTitleEn },
    'grievance' => switch (lang) { AppLang.ml => kLegalGrievanceTitleMl, AppLang.hi => kLegalGrievanceTitleHi, AppLang.en => kLegalGrievanceTitleEn },
    _ => switch (lang) { AppLang.ml => kLegalTcTitleMl, AppLang.hi => kLegalTcTitleHi, AppLang.en => kLegalTcTitleEn },
  };
}

List<LegalSection> legalLocalSections(AppLang lang, String documentType) => switch (documentType) {
      'privacy' => switch (lang) { AppLang.ml => kPrivacySectionsMl, AppLang.hi => kPrivacySectionsHi, AppLang.en => kPrivacySectionsEn },
      'refund' => switch (lang) { AppLang.ml => kRefundSectionsMl, AppLang.hi => kRefundSectionsHi, AppLang.en => kRefundSectionsEn },
      _ => switch (lang) { AppLang.ml => kTcSectionsMl, AppLang.hi => kTcSectionsHi, AppLang.en => kTcSectionsEn },
    };

/// Reusable scrollable legal document viewer with strict zero-mix localization.
class LegalPolicyPage extends StatefulWidget {
  final String title;
  final String documentType;
  const LegalPolicyPage({super.key, required this.title, required this.documentType});
  @override
  State<LegalPolicyPage> createState() => _LegalPolicyPageState();
}

class _LegalPolicyPageState extends State<LegalPolicyPage> {
  final _legalService = LegalService();
  late Future<List<LegalSection>> _sectionsFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sectionsFuture = _legalService.fetchLegalSections(widget.documentType, appLangCode(resolveAppLang(context)));
  }

  @override
  Widget build(BuildContext context) {
    final lang = resolveAppLang(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(legalDocTitle(context, widget.documentType), style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF000080), foregroundColor: Colors.white, elevation: 0,
      ),
      body: FutureBuilder<List<LegalSection>>(
        future: _sectionsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final sections = snapshot.data ?? [];
          if (snapshot.hasError || sections.isEmpty) {
            final local = legalLocalSections(lang, widget.documentType);
            if (local.isNotEmpty) return _buildListView(local);
            return Center(child: Text(switch (lang) { AppLang.ml => kLegalNoInfoMl, AppLang.hi => kLegalNoInfoHi, AppLang.en => kLegalNoInfoEn }));
          }
          return _buildListView(sections);
        },
      ),
    );
  }

  Widget _buildListView(List<LegalSection> sections) => ListView.builder(
        padding: const EdgeInsets.all(20), itemCount: sections.length,
        itemBuilder: (context, i) {
          final s = sections[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.heading, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF000080))),
              const SizedBox(height: 8),
              Text(s.body, style: const TextStyle(fontSize: 14, height: 1.7, color: Colors.black87)),
              if (i < sections.length - 1) const Divider(height: 32),
            ]),
          );
        },
      );
}

void openTermsPage(BuildContext context) => Navigator.push(context, MaterialPageRoute(
  builder: (_) => LegalPolicyPage(title: AppStrings.of(context, 'termsTitle'), documentType: 'terms'),
));
void openPrivacyPage(BuildContext context) => Navigator.push(context, MaterialPageRoute(
  builder: (_) => LegalPolicyPage(title: legalDocTitle(context, 'privacy'), documentType: 'privacy'),
));
void openRefundPage(BuildContext context) => Navigator.push(context, MaterialPageRoute(
  builder: (_) => LegalPolicyPage(title: legalDocTitle(context, 'refund'), documentType: 'refund'),
));
