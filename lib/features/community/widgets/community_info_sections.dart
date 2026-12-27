import 'package:flutter/material.dart';
import '../../../core/config/admin_config.dart';
import '../../../core/localization/app_strings.dart';
import 'community_section_card.dart';

/// Simple high-contrast text section card (used for Sections 5 & 8).
class CommunityTextSection extends StatelessWidget {
  final IconData icon;
  final String titleKey;
  final String bodyKey;

  const CommunityTextSection({
    super.key,
    required this.icon,
    required this.titleKey,
    required this.bodyKey,
  });

  @override
  Widget build(BuildContext context) {
    return CommunitySectionCard(
      icon: icon,
      title: AppStrings.of(context, titleKey),
      child: Text(
        AppStrings.of(context, bodyKey),
        style: const TextStyle(
          fontSize: 13.5,
          color: Color(0xFF1E293B),
          height: 1.5,
        ),
      ),
    );
  }
}

/// Official helpline contact footer inside Section 7 (NO website URLs).
class CommunityHelplineBox extends StatelessWidget {
  const CommunityHelplineBox({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.call_outlined, size: 16, color: Color(0xFF000080)),
            SizedBox(width: 6),
            Text(
              AdminConfig.formattedAdminPhone,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
          ]),
          SizedBox(height: 4),
          Row(children: [
            Icon(Icons.email_outlined, size: 16, color: Color(0xFF000080)),
            SizedBox(width: 6),
            Text(
              AdminConfig.supportEmail,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E293B),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
