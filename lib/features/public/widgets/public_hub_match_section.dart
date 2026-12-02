import 'package:flutter/material.dart';
import '../../registration/public_hub_cashfree_paywall_sheet.dart';

class PublicHubMatchSection extends StatelessWidget {
  const PublicHubMatchSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('സ്ഥിരീകരിച്ച പൊരുത്തങ്ങൾ', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87)),
            Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF22C55E), width: 2.2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF22C55E).withValues(alpha: 0.1),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: const Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundImage: NetworkImage('https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=200'),
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('സുരേഷ് പി.', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87)),
                    SizedBox(height: 4),
                    Text('Age: 30 | Location: Padinjarathara', style: TextStyle(color: Colors.grey, fontSize: 12)),
                    Text(
                      'Clan: പന്തി ശാഖ തറവാട് (Cross-Cousin Match)',
                      style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text('Kinship Relationship', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black87)),
        const SizedBox(height: 10),
        InkWell(
          onTap: () => PublicHubCashfreePaywallSheet.show(context),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFD97706).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD97706), width: 1.2),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock, color: Color(0xFFB45309), size: 20),
                SizedBox(width: 8),
                Text('₹29 അടച്ച് അൺലോക്ക് ചെയ്യാം', style: TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.bold, fontSize: 14)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
