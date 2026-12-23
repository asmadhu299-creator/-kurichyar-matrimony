import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../agent_dashboard/widgets/agent_dashboard_data_helper.dart';
import 'admin_realtime_leads_screen.dart';
import 'public_hub_memberships_page.dart';
import 'widgets/admin_app_update_tab.dart';
import 'widgets/admin_feature_toggle_panel.dart';
import 'widgets/admin_support_contact_tab.dart';
import 'widgets/admin_website_ads_tab.dart';
import 'widgets/ai_training/admin_ai_training_tab.dart';

/// Unified Admin Web Dashboard (`kurichiyar_admin_web` & `/admin` route)
/// featuring guarded access control, Pending Approvals, APK Upload/Delete
/// Manager, Photo/Video Website Ads Manager, Feature Toggles & Memberships.
class AdminWebPortalScreen extends StatefulWidget {
  final int initialTabIndex;

  const AdminWebPortalScreen({
    super.key,
    this.initialTabIndex = 1,
  });

  @override
  State<AdminWebPortalScreen> createState() => _AdminWebPortalScreenState();
}

class _AdminWebPortalScreenState extends State<AdminWebPortalScreen> {
  bool _checkingAuth = true;
  bool _isAuthorized = false;
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialTabIndex.clamp(0, _sections.length - 1);
    _checkAuthorization();
  }

  Future<void> _checkAuthorization() async {
    if (mounted) setState(() => _checkingAuth = true);
    try {
      final result = await AgentDashboardDataHelper.verifyAdminOrAgentAccess();
      if (!mounted) return;
      setState(() {
        _isAuthorized = result.isAdmin || result.isAuthorized;
        _checkingAuth = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isAuthorized = false;
        _checkingAuth = false;
      });
    }
  }

  static const _sections = <({String label, IconData icon})>[
    (label: 'APK റിലീസ്', icon: Icons.system_update_alt_rounded),
    (label: 'വെബ് പരസ്യങ്ങൾ', icon: Icons.campaign_rounded),
    (label: 'അപ്രൂവലുകൾ', icon: Icons.verified_user_rounded),
    (label: 'ഫീച്ചർ കൺട്രോൾ', icon: Icons.tune_rounded),
    (label: '₹29 മെമ്പർഷിപ്പ്', icon: Icons.workspace_premium_rounded),
    (label: 'സപ്പോർട്ട് വിവരങ്ങൾ', icon: Icons.contact_support_rounded),
    (label: 'AI Training', icon: Icons.psychology_rounded),
  ];

  Widget _buildActiveSection() {
    switch (_selectedIndex) {
      case 0:
        return const AdminAppUpdateTab();
      case 1:
        return const AdminWebsiteAdsTab();
      case 2:
        return const AdminRealtimeLeadsScreen(streamLimit: 50);
      case 3:
        return const AdminFeatureTogglePanel();
      case 4:
        return const PublicHubMembershipsPage(embedded: true);
      case 5:
        return const AdminSupportContactTab();
      case 6:
        return const AdminAiTrainingTab();
      default:
        return const AdminAppUpdateTab();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
        title: const Text(
          'Kurichiyar Admin Web',
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        actions: [
          IconButton(
            tooltip: 'പുതുക്കുക / വീണ്ടും പരിശോധിക്കുക',
            onPressed: _checkAuthorization,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: _checkingAuth
            ? const Center(child: CircularProgressIndicator())
            : !_isAuthorized
                ? _buildUnauthorizedView(context)
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 820;
                      if (isWide) {
                        return Row(
                          children: [
                            NavigationRail(
                              selectedIndex: _selectedIndex,
                              onDestinationSelected: (idx) =>
                                  setState(() => _selectedIndex = idx),
                              labelType: NavigationRailLabelType.all,
                              backgroundColor: const Color(0xFFF8FAFC),
                              selectedIconTheme: const IconThemeData(
                                color: Color(0xFF000080),
                              ),
                              selectedLabelTextStyle: const TextStyle(
                                color: Color(0xFF000080),
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                              destinations: _sections
                                  .map(
                                    (s) => NavigationRailDestination(
                                      icon: Icon(s.icon),
                                      label: Text(s.label),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const VerticalDivider(width: 1),
                            Expanded(child: _buildActiveSection()),
                          ],
                        );
                      }

                      return Column(
                        children: [
                          Container(
                            width: double.infinity,
                            color: const Color(0xFFF8FAFC),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: List.generate(_sections.length, (i) {
                                  final item = _sections[i];
                                  final selected = i == _selectedIndex;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      avatar: Icon(
                                        item.icon,
                                        size: 16,
                                        color: selected
                                            ? Colors.white
                                            : const Color(0xFF000080),
                                      ),
                                      label: Text(
                                        item.label,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: selected
                                              ? Colors.white
                                              : Colors.black87,
                                        ),
                                      ),
                                      selected: selected,
                                      selectedColor: const Color(0xFF000080),
                                      onSelected: (_) =>
                                          setState(() => _selectedIndex = i),
                                    ),
                                  );
                                }),
                              ),
                            ),
                          ),
                          const Divider(height: 1),
                          Expanded(child: _buildActiveSection()),
                        ],
                      );
                    },
                  ),
      ),
    );
  }

  Widget _buildUnauthorizedView(BuildContext context) {
    final signedIn =
        Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 54,
                    color: Color(0xFF000080),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'അഡ്മിൻ ലോഗിൻ ആവശ്യമാണ്',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    signedIn
                        ? 'ഈ അക്കൗണ്ടിന് അഡ്മിൻ അനുമതി ലഭ്യമല്ല. അഡ്മിൻ അക്കൗണ്ടിൽ ലോഗിൻ ചെയ്യുക.'
                        : 'APK മാനേജ്മെന്റ്, പരസ്യങ്ങൾ, അപ്രൂവലുകൾ എന്നിവ നിയന്ത്രിക്കാൻ ദയവായി അഡ്മിൻ അക്കൗണ്ടിൽ ലോഗിൻ ചെയ്യുക.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () async {
                          await Navigator.pushNamed(context, '/login');
                          await _checkAuthorization();
                        },
                        icon: const Icon(Icons.login),
                        label: const Text('ലോഗിൻ ചെയ്യുക'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF000080),
                          foregroundColor: Colors.white,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _checkAuthorization,
                        icon: const Icon(Icons.refresh),
                        label: const Text('വീണ്ടും പരിശോധിക്കുക'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
