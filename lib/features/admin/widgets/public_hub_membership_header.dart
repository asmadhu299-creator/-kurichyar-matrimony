import 'package:flutter/material.dart';
import '../../registration/public_hub_cashfree_paywall_sheet.dart';

/// Header summary, search, status filters, and direct ₹29 payment sheet trigger.
class PublicHubMembershipHeader extends StatelessWidget {
  final int paidCount;
  final double totalAmount;
  final String filter;
  final ValueChanged<String> onFilterChanged;
  final ValueChanged<String> onQueryChanged;

  const PublicHubMembershipHeader({
    super.key,
    required this.paidCount,
    required this.totalAmount,
    required this.filter,
    required this.onFilterChanged,
    required this.onQueryChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      color: const Color(0xFFF1F5F9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'ആകെ PAID: $paidCount • ആകെ തുക: ₹${totalAmount.toStringAsFixed(0)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF000080)),
                ),
              ),
              TextButton.icon(
                onPressed: () => PublicHubCashfreePaywallSheet.show(context),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('₹29 ഷീറ്റ്'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(
              hintText: 'പേര്, മൊബൈൽ, ഇമെയിൽ തിരയുക...',
              prefixIcon: Icon(Icons.search, size: 18),
              filled: true, fillColor: Colors.white, isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: onQueryChanged,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final f in const [('ALL', 'എല്ലാം'), ('PAID', 'PAID'), ('PENDING', 'Pending/Failed')])
                ChoiceChip(
                  label: Text(f.$2),
                  selected: filter == f.$1,
                  onSelected: (_) => onFilterChanged(f.$1),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
