import 'package:flutter/material.dart';
import 'widgets/samudayam_committee_contacts_section.dart';
import 'widgets/samudayam_events_calendar_section.dart';
import 'widgets/samudayam_header_card.dart';
import 'widgets/samudayam_moiety_rules_section.dart';
import 'widgets/samudayam_proverbs_heritage_section.dart';
import 'widgets/samudayam_qr_share_section.dart';
import 'widgets/samudayam_registration_checklist_section.dart';
import 'widgets/samudayam_tharavadu_directory_section.dart';
import 'widgets/samudayam_tharavadu_request_section.dart';
import 'widgets/samudayam_verification_security_section.dart';

/// Clean, high-contrast light-UI "സമുദായം" screen displaying all 10 community sections in order.
class SamudayamScreen extends StatelessWidget {
  const SamudayamScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('സമുദായം (Samudayam)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(14),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SamudayamHeaderCard(),
            SamudayamTharavaduDirectorySection(),
            SamudayamMoietyRulesSection(),
            SamudayamProverbsHeritageSection(),
            SamudayamRegistrationChecklistSection(),
            SamudayamEventsCalendarSection(),
            SamudayamCommitteeContactsSection(),
            SamudayamVerificationSecuritySection(),
            SamudayamTharavaduRequestSection(),
            SamudayamQrShareSection(),
          ],
        ),
      ),
    );
  }
}
