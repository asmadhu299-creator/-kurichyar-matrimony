import 'package:flutter/material.dart';
import '../../../core/services/main_screen_access_guard.dart';
import '../../../core/services/registration_route_helper.dart';
import '../../registration/public_hub_cashfree_paywall_sheet.dart';
import 'public_hub_search_bar.dart';

Future<void> handlePublicHubRegisterTap(BuildContext context) async {
  final status = await RegistrationRouteHelper.getUserVerificationStatus();
  if (!context.mounted) return;
  if (status == 'pending' || status == 'rejected') {
    Navigator.pushNamed(context, '/waiting');
  } else if (status == 'approved') {
    await MainScreenAccessGuard.navigateIfAllowed(context);
  } else {
    PublicHubCashfreePaywallSheet.show(context);
  }
}

class PublicHubHeroSection extends StatelessWidget {
  const PublicHubHeroSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const PublicHubSearchBar(),
        const SizedBox(height: 14),
        InkWell(
          onTap: () => handlePublicHubRegisterTap(context),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 105,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              image: const DecorationImage(
                image: NetworkImage('https://images.unsplash.com/photo-1544005313-94ddf0286df2?w=400'),
                fit: BoxFit.cover,
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.75),
                    Colors.black.withValues(alpha: 0.15),
                  ],
                ),
              ),
              alignment: Alignment.bottomCenter,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('കുറിച്ച്യർ മാട്രിമോണി', style: TextStyle(color: Colors.amber, fontSize: 14, fontWeight: FontWeight.bold)),
                      SizedBox(height: 2),
                      Text('അംഗമാകാൻ ഇപ്പോൾ രജിസ്റ്റർ ചെയ്യൂ', style: TextStyle(color: Colors.white, fontSize: 12)),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(color: const Color(0xFF22C55E), borderRadius: BorderRadius.circular(12)),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.person_add, color: Colors.white, size: 16),
                        SizedBox(width: 6),
                        Text('രജിസ്റ്റർ ചെയ്യുക', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
