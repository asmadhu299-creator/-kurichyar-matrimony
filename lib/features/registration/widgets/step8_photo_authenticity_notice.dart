import 'package:flutter/material.dart';

/// Step 8 (`P-108`) Malayalam authenticity notice explaining why AI-generated
/// or appearance-altering photos and screenshots are disallowed, and showing
/// the current photo review status (`pending_review`).
class Step8PhotoAuthenticityNotice extends StatelessWidget {
  final String? reviewStatus;
  final bool hasUploadedPhoto;

  const Step8PhotoAuthenticityNotice({
    super.key,
    this.reviewStatus,
    this.hasUploadedPhoto = false,
  });

  @override
  Widget build(BuildContext context) {
    final isPendingReview =
        hasUploadedPhoto || reviewStatus == 'pending_review';

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFCD34D), width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.verified_user_outlined,
                  color: Color(0xFFB45309),
                  size: 20,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'യഥാർത്ഥ ഫോട്ടോ നിർബന്ധമാണ് (ശ്രദ്ധിക്കുക)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'വിശ്വാസ്യതയ്ക്കും നേരിട്ടുള്ള വിവാഹ കൂടിക്കാഴ്ചകൾക്കും നിങ്ങളുടെ യഥാർത്ഥ മുഖം വ്യക്തമായി കാണുന്ന ഫോട്ടോ അനിവാര്യമാണ്.\n'
            'AI നിർമ്മിത ഫോട്ടോകൾ, രൂപം മാറ്റുന്ന AI എഡിറ്റുകൾ, സ്ക്രീൻഷോട്ടുകൾ എന്നിവ അനുവദനീയമല്ല. സാധാരണ ക്യാമറയിലോ ഗാലറിയിലോ ഉള്ള യഥാർത്ഥ ഫോട്ടോ മാത്രം അപ്‌ലോഡ് ചെയ്യുക.',
            style: TextStyle(
              fontSize: 12.2,
              height: 1.45,
              color: Color(0xFF78350F),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isPendingReview
                  ? const Color(0xFFE0F2FE)
                  : const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isPendingReview
                    ? const Color(0xFF7DD3FC)
                    : const Color(0xFFFDE68A),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  isPendingReview
                      ? Icons.hourglass_top_rounded
                      : Icons.admin_panel_settings_outlined,
                  size: 15,
                  color: isPendingReview
                      ? const Color(0xFF0369A1)
                      : const Color(0xFF92400E),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    isPendingReview
                        ? 'അഡ്മിൻ പരിശോധന സ്റ്റാറ്റസ്: Pending Review'
                        : 'അപ്‌ലോഡ് ചെയ്യുന്ന ഫോട്ടോ അഡ്മിൻ പരിശോധനയ്ക്ക് (Pending Review) സമർപ്പിക്കപ്പെടും.',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: isPendingReview
                          ? const Color(0xFF0369A1)
                          : const Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
