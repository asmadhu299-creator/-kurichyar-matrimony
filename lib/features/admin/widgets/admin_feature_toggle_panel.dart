import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/services/feature_toggle_service.dart';
import '../public_hub_memberships_page.dart';
import 'admin_app_update_tab.dart';
import 'admin_data_reset_card.dart';
import 'admin_toggle_card.dart';
import 'admin_toggle_sheet_helper.dart';
import 'admin_website_ads_tab.dart';

/// Admin Feature, Test-Data Reset, and ₹29 Membership Payments Panel.
class AdminFeatureTogglePanel extends StatefulWidget {
  const AdminFeatureTogglePanel({super.key});

  static Future<void> showAsBottomSheet(BuildContext context) =>
      AdminToggleSheetHelper.showAsBottomSheet(context, const AdminFeatureTogglePanel());

  static void openScreen(BuildContext context) =>
      AdminToggleSheetHelper.openScreen(context, const AdminFeatureTogglePanel());

  @override
  State<AdminFeatureTogglePanel> createState() => _AdminFeatureTogglePanelState();
}

class _AdminFeatureTogglePanelState extends State<AdminFeatureTogglePanel> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> _updateFeatureToggle(String featureKey, bool value) async {
    try {
      await _firestore.collection('admin_settings').doc('feature_flags').set(
        {featureKey: value}, SetOptions(merge: true),
      );
      FeatureToggleService.instance.setFeatureOverride(featureKey, value);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(value ? 'ഫീച്ചർ ഓൺ ആക്കി' : 'ഫീച്ചർ ഓഫ് ആക്കി - "Coming Soon" കാണിക്കും'),
        backgroundColor: value ? const Color(0xFF166534) : const Color(0xFF991B1B),
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('പിശക്: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Widget _buildFeatureControls() {
    return StreamBuilder<DocumentSnapshot>(
      stream: _firestore.collection('admin_settings').doc('feature_flags').snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() as Map<String, dynamic>? ?? {};
        final bool isFamilyTreeEnabled = data['is_family_tree_enabled'] ?? false;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('ആപ്പ് ഫീച്ചർ കൺട്രോൾ', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('കുടുംബമാല ഓഫായിരിക്കുമ്പോൾ "Coming Soon" കാണിക്കും.', style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
            const SizedBox(height: 14),
            AdminToggleCard(
              title: 'കുടുംബമാല / ഫാമിലി ട്രീ (Family Tree)',
              icon: Icons.account_tree_outlined,
              value: isFamilyTreeEnabled,
              onChanged: (v) => _updateFeatureToggle('is_family_tree_enabled', v),
            ),
            const SizedBox(height: 16),
            const AdminDataResetCard(),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          const Material(
            color: Color(0xFFF8FAFC),
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: Color(0xFF000080),
              unselectedLabelColor: Colors.black54,
              indicatorColor: Color(0xFF000080),
              tabs: [
                Tab(icon: Icon(Icons.tune, size: 18), text: 'ഫീച്ചർ കൺട്രോൾ'),
                Tab(icon: Icon(Icons.system_update_alt_rounded, size: 18), text: 'ആപ്പ് അപ്‌ഡേറ്റ്'),
                Tab(icon: Icon(Icons.campaign_rounded, size: 18), text: 'പരസ്യങ്ങൾ (Ads)'),
                Tab(icon: Icon(Icons.workspace_premium_rounded, size: 18), text: '₹29 മെമ്പർഷിപ്പ്'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildFeatureControls(),
                const AdminAppUpdateTab(),
                const AdminWebsiteAdsTab(),
                const PublicHubMembershipsPage(embedded: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
