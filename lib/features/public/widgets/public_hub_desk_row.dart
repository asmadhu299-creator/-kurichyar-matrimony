import 'package:flutter/material.dart';
import '../../moiety_checker/checker_screen.dart';
import '../../registration/public_hub_cashfree_paywall_sheet.dart';
import 'public_hub_login_bar.dart';

class PublicHubDeskRow extends StatelessWidget {
  const PublicHubDeskRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            _tile(
              title: 'Moiety\nChecker',
              color: const Color(0xFFFFE4E6),
              icon: Icons.favorite,
              iconColor: Colors.pink,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MoietyCheckerScreen(isGuest: true)),
              ),
            ),
            const SizedBox(width: 10),
            _tile(
              title: 'Matches\nDesk',
              color: const Color(0xFFE0F2FE),
              icon: Icons.groups,
              iconColor: Colors.blue,
              onTap: () => PublicHubCashfreePaywallSheet.show(context),
            ),
            const SizedBox(width: 10),
            _tile(
              title: 'Events\nGuide',
              color: const Color(0xFFFEF3C7),
              icon: Icons.calendar_month,
              iconColor: Colors.amber.shade800,
              onTap: () => PublicHubCashfreePaywallSheet.show(context),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const PublicHubLoginBar(),
      ],
    );
  }

  Widget _tile({
    required String title,
    required Color color,
    required IconData icon,
    required Color iconColor,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 75,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 10, color: Colors.black87, height: 1.1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
