import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/public_hub_membership_service.dart';

/// Displays Name, Phone Number, and ₹29 Payment details for an entry.
class PublicHubMembershipCard extends StatelessWidget {
  final PublicHubMembershipEntry entry;
  const PublicHubMembershipCard({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final isPaid = entry.isPaid;
    final isFailed = entry.paymentStatus == 'FAILED';
    final statusColor = isPaid
        ? Colors.green.shade800
        : (isFailed ? Colors.red.shade700 : Colors.orange.shade800);
    final dateText = entry.createdAt != null
        ? DateFormat('dd/MM/yyyy hh:mm a').format(entry.createdAt!)
        : 'സമയം ലഭ്യമല്ല';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 1.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: statusColor.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: statusColor.withValues(alpha: 0.12),
              child: Icon(Icons.workspace_premium_rounded, color: statusColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.fullName.isEmpty ? 'അംഗം' : entry.fullName,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 3),
                  Text('മൊബൈൽ: ${entry.phoneNumber}', style: const TextStyle(fontSize: 13)),
                  if (entry.email.isNotEmpty)
                    Text('ഇമെയിൽ: ${entry.email}', style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                  Text('$dateText • ${entry.orderId}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '₹${entry.amount.toStringAsFixed(0)}',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: statusColor),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    entry.paymentStatus,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
