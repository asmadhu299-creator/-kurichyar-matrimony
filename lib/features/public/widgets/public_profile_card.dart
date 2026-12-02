import 'package:flutter/material.dart';
import '../../../core/widgets/universal_profile_card.dart';
import '../../registration/public_hub_cashfree_paywall_sheet.dart';

class PublicProfileCard extends StatelessWidget {
  final Map<String, dynamic> profile;
  const PublicProfileCard({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    final bool isApproved =
        profile['is_approved'] == true ||
        profile['is_approved']?.toString().toLowerCase() == 'true' ||
        (profile['registration_status'] ?? '').toString().toLowerCase() == 'approved' ||
        (profile['account_status'] ?? '').toString().toLowerCase() == 'approved' ||
        (profile['verification_status'] ?? '').toString().toLowerCase() == 'approved' ||
        (profile['approval_status'] ?? '').toString().toLowerCase() == 'approved';

    if (!isApproved) return const SizedBox.shrink();

    return UniversalProfileCard(
      rawProfileData: profile,
      isGuest: true,
      onRegisterLogin: () => PublicHubCashfreePaywallSheet.show(context),
    );
  }
}
