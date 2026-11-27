import 'package:flutter/material.dart';
import '../../core/utils/mock_data.dart';
import 'review_queue_tab.dart';
import 'forwarded_profiles_tab.dart';
import 'agent_qr_scanner_screen.dart';
import 'agent_fast_registration_screen.dart';
import 'agent_clients_tab.dart';
import 'agent_reference_viewer_tab.dart';
import 'agent_reward_wallet_page.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/config/admin_config.dart';
import '../admin/widgets/admin_feature_toggle_panel.dart';

class AgentDashboardShell extends StatefulWidget {
  const AgentDashboardShell({super.key});

  @override
  State<AgentDashboardShell> createState() => _AgentDashboardShellState();
}

class _AgentDashboardShellState extends State<AgentDashboardShell> {
  int _currentIndex = 0;
  String _noticeText = '';

  int _totalPoints = 0;

  @override
  void initState() {
    super.initState();
    _fetchNotice();
    _fetchWalletPoints();
  }

  Future<void> _fetchWalletPoints() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final doc = await FirebaseFirestore.instance
          .collection('agent_rewards')
          .doc(user.uid)
          .get();
      if (doc.exists && mounted) {
        setState(() => _totalPoints = doc.data()?['total_points'] ?? 0);
      } else {
        final q = await FirebaseFirestore.instance
            .collection('agent_rewards')
            .where('agent_id', isEqualTo: user.uid)
            .limit(1)
            .get();
        if (q.docs.isNotEmpty && mounted) {
          setState(() => _totalPoints = q.docs.first.data()['total_points'] ?? 0);
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchNotice() async {
    try {
      final query = await FirebaseFirestore.instance
          .collection('agent_notices')
          .where('is_active', isEqualTo: true)
          .orderBy('created_at', descending: true)
          .limit(1)
          .get();
      if (query.docs.isNotEmpty && mounted) {
        setState(() => _noticeText = query.docs.first.data()['message'] ?? '');
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final agent = MockData().currentUser;
    final bool isAdmin = agent?.isAdmin == true ||
        agent?.role == 'admin' ||
        agent?.role == 'super_admin' ||
        AdminConfig.isSuperAdmin(
          phone: agent?.guardianPhone ?? agent?.publicDisplayNumber,
          email: agent?.email,
        );

    if (agent == null || (!agent.isAgent && !isAdmin)) {
      return const Scaffold(body: Center(child: Text('Unauthorized')));
    }

    final pages = [
      const ReviewQueueTab(),
      const ForwardedProfilesTab(),
      const AgentClientsTab(),
      const AgentReferenceViewerTab(),
      _buildAgentProfileTab(agent, isAdmin: isAdmin),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(isAdmin ? 'Admin Dashboard: ${agent.name}' : 'Agent Dashboard: ${agent.name}'),
        backgroundColor: isAdmin ? const Color(0xFF000080) : Colors.indigo.shade900,
        foregroundColor: Colors.white,
        actions: [
          if (isAdmin)
            IconButton(
              icon: const Icon(Icons.tune),
              tooltip: 'ആപ്പ് ഫീച്ചർ കൺട്രോൾ (Feature Controls)',
              onPressed: () => AdminFeatureTogglePanel.showAsBottomSheet(context),
            ),
          IconButton(
            icon: const Icon(Icons.people_alt_outlined),
            tooltip: 'Go to Matrimony App',
            onPressed: () {
              Navigator.pushReplacementNamed(context, '/dashboard');
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await MockData().logout();
              if (context.mounted) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/login',
                  (route) => false,
                );
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (_noticeText.isNotEmpty)
            Container(
              width: double.infinity,
              color: Colors.amber.shade200,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.campaign, color: Colors.deepOrange),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _noticeText,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(child: pages[_currentIndex]),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Colors.indigo.shade900,
        unselectedItemColor: Colors.grey.shade600,
        iconSize: 22,
        selectedFontSize: 11,
        unselectedFontSize: 10,
        showUnselectedLabels: true,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.pending_actions),
            label: 'Review Queue',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.verified),
            label: 'Forwarded',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.group), label: 'Clients'),
          BottomNavigationBarItem(
            icon: Icon(Icons.screen_search_desktop),
            label: 'Viewer',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'My Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildAgentProfileTab(dynamic agent, {bool isAdmin = false}) {
    final photoUrl = (agent?.photoUrl ?? '').toString().trim();
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 50,
              backgroundColor: Colors.grey.shade200,
              backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
              child: photoUrl.isEmpty
                  ? const Icon(Icons.person, size: 50, color: Colors.grey)
                  : null,
            ),
            const SizedBox(height: 16),
            Text(
              agent.name ?? 'Agent',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Agent Code: ${agent.agentCode ?? "-"}',
              style: const TextStyle(fontSize: 18, color: Colors.indigo),
            ),
            const SizedBox(height: 24),
            FutureBuilder<QuerySnapshot>(
              future: FirebaseFirestore.instance
                  .collection('agent_clients')
                  .where('agent_id', isEqualTo: agent.id)
                  .get(),
              builder: (context, snapshot) {
                final count = snapshot.data?.docs.length ?? 0;
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.analytics),
                    title: const Text('Profiles Managed / Verified'),
                    trailing: Text(
                      '$count',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            Card(
              color: Colors.amber.shade100,
              child: ListTile(
                leading: const Icon(
                  Icons.account_balance_wallet,
                  color: Colors.orange,
                ),
                title: const Text('My Reward Wallet'),
                subtitle: Text(
                  'Total Points: $_totalPoints',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
                trailing: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AgentRewardWalletPage(),
                      ),
                    ).then((_) => _fetchWalletPoints());
                  },
                  child: const Text('Points History'),
                ),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AgentFastRegistrationScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.person_add),
              label: const Text('Create Profile for Client'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
              ),
            ),
            if (isAdmin) ...[
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => AdminFeatureTogglePanel.openScreen(context),
                icon: const Icon(Icons.tune),
                label: const Text('ആപ്പ് ഫീച്ചർ കൺട്രോൾ (App Feature Controls)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF000080),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                ),
              ),
            ],
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AgentQrScannerScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Scan User QR Code directly'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo.shade900,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
