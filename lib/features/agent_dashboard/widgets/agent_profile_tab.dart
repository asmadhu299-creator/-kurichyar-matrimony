import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../admin/public_hub_memberships_page.dart';
import '../../admin/widgets/admin_data_reset_card.dart';
import '../../admin/widgets/admin_feature_toggle_panel.dart';
import '../agent_fast_registration_screen.dart';
import 'agent_profile_stats_card.dart';

/// Admin/Agent profile and database stats tab.
class AgentProfileTab extends StatelessWidget {
  final UserProfile? agent;
  final bool isAdmin;
  final int totalPoints;
  final VoidCallback onRefresh;

  const AgentProfileTab({
    super.key,
    required this.agent,
    required this.isAdmin,
    required this.totalPoints,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final current = agent;
    final photoUrl = (current?.photoUrl ?? '').trim();
    final hasPhoto = photoUrl.startsWith('http');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          CircleAvatar(
            radius: 44,
            backgroundColor: Colors.grey.shade200,
            backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
            child: hasPhoto ? null : const Icon(Icons.person, size: 44, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          Text(current?.name ?? 'Administrator', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          Text(
            isAdmin ? 'Administrator' : 'Code: ${current?.agentCode ?? "-"}',
            style: const TextStyle(fontSize: 15, color: Colors.indigo),
          ),
          const SizedBox(height: 20),
          if (current != null)
            AgentProfileStatsCard(
              agent: current,
              isAdmin: isAdmin,
              totalPoints: totalPoints,
              onRefresh: onRefresh,
            ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AgentFastRegistrationScreen()),
            ),
            icon: const Icon(Icons.person_add),
            label: const Text('Create Profile for Client'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 46),
            ),
          ),
          if (isAdmin) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PublicHubMembershipsPage()),
              ),
              icon: const Icon(Icons.workspace_premium_rounded),
              label: const Text('പബ്ലിക് ഹബ് ₹29 മെമ്പർഷിപ്പ്'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber.shade800,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 46),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => AdminFeatureTogglePanel.openScreen(context),
              icon: const Icon(Icons.tune),
              label: const Text('ആപ്പ് ഫീച്ചർ കൺട്രോൾ'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF000080),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 46),
              ),
            ),
            const SizedBox(height: 12),
            AdminDataResetCard(onResetCompleted: onRefresh),
          ],
        ],
      ),
    );
  }
}
