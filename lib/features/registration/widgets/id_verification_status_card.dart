import 'package:flutter/material.dart';
import '../../../core/services/id_verification_calculator.dart';

/// Displays calculated verification status from captured photo + ID number.
class IdVerificationStatusCard extends StatelessWidget {
  final IdVerificationSummary summary;

  const IdVerificationStatusCard({
    super.key,
    required this.summary,
  });

  @override
  Widget build(BuildContext context) {
    final isMl = Localizations.localeOf(context).languageCode == 'ml';
    final text = isMl ? summary.labelMl : summary.labelEn;
    final bool strong = summary.numberMatchesPhoto && summary.overallScore >= 75;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: strong ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: strong ? const Color(0xFF93C5FD) : const Color(0xFFCBD5E1),
        ),
      ),
      child: Row(
        children: [
          Icon(
            strong ? Icons.verified_rounded : Icons.fact_check_outlined,
            size: 18,
            color: strong ? const Color(0xFF1D4ED8) : const Color(0xFF475569),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: strong ? const Color(0xFF1E3A8A) : const Color(0xFF334155),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
