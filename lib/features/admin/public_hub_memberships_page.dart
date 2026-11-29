import 'package:flutter/material.dart';
import 'services/public_hub_membership_service.dart';
import 'widgets/public_hub_membership_card.dart';
import 'widgets/public_hub_membership_header.dart';

/// Dedicated Admin page for "കുറിച്ച്യർ പബ്ലിക് ഹബ് ലൈഫ്ടൈം മെമ്പർഷിപ്പ്" (₹29 Cashfree).
class PublicHubMembershipsPage extends StatefulWidget {
  final bool embedded;
  const PublicHubMembershipsPage({super.key, this.embedded = false});

  @override
  State<PublicHubMembershipsPage> createState() => _PublicHubMembershipsPageState();
}

class _PublicHubMembershipsPageState extends State<PublicHubMembershipsPage> {
  String _filter = 'ALL';
  String _query = '';

  List<PublicHubMembershipEntry> _applyFilter(List<PublicHubMembershipEntry> items) {
    final q = _query.trim().toLowerCase();
    return items.where((e) {
      if (_filter == 'PAID' && !e.isPaid) return false;
      if (_filter == 'PENDING' && e.isPaid) return false;
      if (q.isEmpty) return true;
      return e.fullName.toLowerCase().contains(q) ||
          e.phoneNumber.toLowerCase().contains(q) ||
          e.email.toLowerCase().contains(q);
    }).toList();
  }

  Widget _buildBody() {
    return StreamBuilder<List<PublicHubMembershipEntry>>(
      stream: PublicHubMembershipService.streamEntries(),
      builder: (context, snap) {
        final all = snap.data ?? const [];
        final paid = all.where((e) => e.isPaid).toList();
        final totalAmount = paid.fold<double>(0, (sum, e) => sum + e.amount);
        final filtered = _applyFilter(all);

        return Column(
          children: [
            PublicHubMembershipHeader(
              paidCount: paid.length,
              totalAmount: totalAmount,
              filter: _filter,
              onFilterChanged: (v) => setState(() => _filter = v),
              onQueryChanged: (v) => setState(() => _query = v),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('₹29 മെമ്പർഷിപ്പ് പേയ്‌മെന്റുകൾ ഒന്നും ലഭ്യമല്ല.'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(14),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) => PublicHubMembershipCard(entry: filtered[i]),
                    ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _buildBody();
    return Scaffold(
      appBar: AppBar(
        title: const Text('പബ്ലിക് ഹബ് ₹29 മെമ്പർഷിപ്പ്', style: TextStyle(fontSize: 16)),
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
      ),
      body: _buildBody(),
    );
  }
}
