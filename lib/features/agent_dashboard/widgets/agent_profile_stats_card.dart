import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../agent_reward_wallet_page.dart';

/// Displays live database profile count and reward wallet cards on Admin profile tab.
class AgentProfileStatsCard extends StatelessWidget {
  final UserProfile agent;
  final bool isAdmin;
  final int totalPoints;
  final VoidCallback onRefresh;

  const AgentProfileStatsCard({
    super.key,
    required this.agent,
    required this.isAdmin,
    required this.totalPoints,
    required this.onRefresh,
  });

  Future<QuerySnapshot> _loadStats() {
    if (Firebase.apps.isEmpty) return Future.error('offline');
    final db = FirebaseFirestore.instance;
    return isAdmin
        ? db.collection('kurichiyar_profiles').limit(300).get(const GetOptions(source: Source.serverAndCache))
        : db.collection('agent_clients').where('agent_id', isEqualTo: agent.id).limit(200).get(const GetOptions(source: Source.serverAndCache));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FutureBuilder<QuerySnapshot>(
          future: _loadStats(),
          builder: (_, snapshot) {
            final docs = snapshot.data?.docs ?? const [];
            final count = isAdmin
                ? docs.where((d) {
                    final m = d.data() as Map<String, dynamic>? ?? {};
                    final role = (m['role'] ?? '').toString().toLowerCase();
                    return m['is_deleted'] != true &&
                        m['is_admin'] != true &&
                        m['isAdmin'] != true &&
                        role != 'admin' &&
                        role != 'super_admin';
                  }).length
                : docs.length;
            return Card(
              child: ListTile(
                leading: const Icon(Icons.analytics),
                title: Text(isAdmin ? 'Total Database Profiles' : 'Profiles Managed'),
                trailing: Text(
                  '$count',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Card(
          color: Colors.amber.shade100,
          child: ListTile(
            leading: const Icon(Icons.account_balance_wallet, color: Colors.orange),
            title: const Text('Reward Wallet'),
            subtitle: Text('Total Points: $totalPoints'),
            trailing: ElevatedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AgentRewardWalletPage()),
              ).then((_) => onRefresh()),
              child: const Text('History'),
            ),
          ),
        ),
      ],
    );
  }
}
