import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import '../admin/widgets/admin_feature_toggle_panel.dart';
import 'agent_clients_tab.dart';
import 'agent_reference_viewer_tab.dart';
import 'forwarded_profiles_tab.dart';
import 'review_queue_tab.dart';
import 'widgets/agent_dashboard_data_helper.dart';
import 'widgets/agent_dashboard_nav.dart';
import 'widgets/agent_notice_banner.dart';
import 'widgets/agent_profile_tab.dart';

/// Admin & authorized verification dashboard shell backed by live Firestore data.
class AgentDashboardShell extends StatefulWidget {
  const AgentDashboardShell({super.key});
  @override
  State<AgentDashboardShell> createState() => _AgentDashboardShellState();
}

class _AgentDashboardShellState extends State<AgentDashboardShell> {
  int _currentIndex = 0;
  String _noticeText = '';
  int _totalPoints = 0;
  bool _isChecking = true;
  bool _isAuthorized = false;
  bool _isAdmin = false;
  UserProfile? _currentUser;

  @override
  void initState() {
    super.initState();
    _initializeShell();
  }

  Future<void> _initializeShell() async {
    final result = await AgentDashboardDataHelper.verifyAdminOrAgentAccess();
    final notice = await AgentDashboardDataHelper.fetchActiveNotice();
    final points = await AgentDashboardDataHelper.fetchWalletPoints();

    if (mounted) {
      setState(() {
        _isChecking = false;
        _isAuthorized = result.isAuthorized;
        _isAdmin = result.isAdmin;
        _currentUser = result.user;
        _noticeText = notice;
        _totalPoints = points;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(color: Color(0xFF000080)),
              const SizedBox(height: 16),
              Text(
                'അഡ്മിൻ പ്രവേശനം പരിശോധിക്കുന്നു...',
                style: TextStyle(fontSize: 14, color: const Color(0xFF334155), fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
    }

    if (!_isAuthorized) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.shield_outlined, size: 64, color: Color(0xFF000080)),
                const SizedBox(height: 16),
                const Text(
                  'അഡ്മിൻ അനുമതി ആവശ്യമാണ്',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF000080)),
                ),
                const SizedBox(height: 8),
                const Text(
                  'ഈ പേജ് കാണാൻ അഡ്മിൻ അല്ലെങ്കിൽ ഏജന്റ് അക്കൗണ്ട് പ്രവേശനം ആവശ്യമാണ്.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 13.5),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false),
                  icon: const Icon(Icons.login_rounded),
                  label: const Text('ലോഗിൻ ചെയ്യുക'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF000080),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => Navigator.pushNamedAndRemoveUntil(context, '/guest', (_) => false),
                  child: const Text('ഗസ്റ്റ് പേജിലേക്ക് പോകുക'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final user = _currentUser ?? MockData().currentUser;
    final displayName = (user?.name.isNotEmpty == true && user?.name != 'അംഗം')
        ? user!.name
        : (_isAdmin ? 'അഡ്മിൻ' : 'ഏജന്റ്');

    final pages = [
      ReviewQueueTab(currentUser: user),
      ForwardedProfilesTab(currentUser: user),
      AgentClientsTab(currentUser: user),
      const AgentReferenceViewerTab(),
      AgentProfileTab(agent: user, isAdmin: _isAdmin, totalPoints: _totalPoints, onRefresh: _initializeShell),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_isAdmin ? 'അഡ്മിൻ ഡാഷ്‌ബോർഡ്: $displayName' : 'ഏജന്റ് ഡാഷ്‌ബോർഡ്: $displayName'),
        backgroundColor: _isAdmin ? const Color(0xFF000080) : Colors.indigo.shade900,
        foregroundColor: Colors.white,
        actions: [
          if (_isAdmin)
            IconButton(icon: const Icon(Icons.tune), onPressed: () => AdminFeatureTogglePanel.showAsBottomSheet(context)),
          IconButton(icon: const Icon(Icons.people_alt_outlined), onPressed: () => Navigator.pushReplacementNamed(context, '/dashboard')),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await MockData().logout();
              if (context.mounted) Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
            },
          ),
        ],
      ),
      body: Column(children: [AgentNoticeBanner(noticeText: _noticeText), Expanded(child: pages[_currentIndex])]),
      bottomNavigationBar: AgentDashboardNav(currentIndex: _currentIndex, onTap: (i) => setState(() => _currentIndex = i)),
    );
  }
}
