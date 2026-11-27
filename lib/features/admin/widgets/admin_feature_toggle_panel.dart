import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/services/feature_toggle_service.dart';

// Admin Feature Control Screen / Widget
class AdminFeatureTogglePanel extends StatefulWidget {
  const AdminFeatureTogglePanel({super.key});

  /// Opens the feature toggle controls as a bottom sheet
  static Future<void> showAsBottomSheet(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.7,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'അഡ്മിൻ ഫീച്ചർ നിയന്ത്രണം',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            const Expanded(child: AdminFeatureTogglePanel()),
          ],
        ),
      ),
    );
  }

  /// Opens the feature toggle controls as a full screen
  static void openScreen(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('ആപ്പ് ഫീച്ചർ കൺട്രോൾ'),
            backgroundColor: const Color(0xFF000080),
            foregroundColor: Colors.white,
          ),
          body: const AdminFeatureTogglePanel(),
        ),
      ),
    );
  }

  @override
  _AdminFeatureTogglePanelState createState() => _AdminFeatureTogglePanelState();
}

class _AdminFeatureTogglePanelState extends State<AdminFeatureTogglePanel> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> _updateFeatureToggle(String featureKey, bool value) async {
    try {
      await _firestore.collection('admin_settings').doc('feature_flags').set({
        featureKey: value,
      }, SetOptions(merge: true));

      // Instant local feedback
      FeatureToggleService.instance.setFeatureOverride(featureKey, value);

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              value
                  ? 'ഫീച്ചർ ഓൺ ആക്കി (Feature Enabled)'
                  : 'ഫീച്ചർ ഓഫ് ആക്കി - മെയിൻ ആപ്പിൽ "Coming Soon" കാണിക്കും',
            ),
            backgroundColor: value ? const Color(0xFF166534) : const Color(0xFF991B1B),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('അപ്‌ഡേറ്റ് പരാജയപ്പെട്ടു: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: _firestore.collection('admin_settings').doc('feature_flags').snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() as Map<String, dynamic>? ?? {};
        bool isAgentRegEnabled = data['is_agent_reg_enabled'] ?? true;
        bool isFamilyTreeEnabled = data['is_family_tree_enabled'] ?? true;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'ആപ്പ് ഫീച്ചർ കൺട്രോൾ (App Feature Controls)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'പ്രവർത്തനരഹിതമാക്കുന്ന ബട്ടണുകളിൽ ഉപയോക്താക്കൾ അമർത്തുമ്പോൾ "ഉടൻ വരുന്നു (Coming Soon)" സന്ദേശം കാണിക്കുകയും നാവിഗേഷൻ തടയുകയും ചെയ്യും.',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: isAgentRegEnabled ? Colors.green.shade200 : Colors.red.shade200,
                  width: 1.5,
                ),
              ),
              child: SwitchListTile(
                secondary: CircleAvatar(
                  backgroundColor: isAgentRegEnabled ? Colors.green.shade50 : Colors.red.shade50,
                  child: Icon(
                    Icons.badge_outlined,
                    color: isAgentRegEnabled ? Colors.green.shade800 : Colors.red.shade800,
                  ),
                ),
                title: const Text(
                  'ഏജന്റ് രജിസ്ട്രേഷൻ / ലോഗിൻ (Agent Registration/Login)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  isAgentRegEnabled
                      ? 'പ്രവർത്തനക്ഷമം (Active) - ഉപയോക്താക്കൾക്ക് പ്രവേശിക്കാം'
                      : 'ഓഫ് ചെയ്താൽ മെയിൻ ആപ്പിൽ "Coming Soon" കാണിക്കും',
                  style: TextStyle(
                    color: isAgentRegEnabled ? Colors.green.shade700 : Colors.red.shade700,
                    fontSize: 12,
                  ),
                ),
                value: isAgentRegEnabled,
                activeColor: const Color(0xFF166534),
                onChanged: (val) => _updateFeatureToggle('is_agent_reg_enabled', val),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: isFamilyTreeEnabled ? Colors.green.shade200 : Colors.red.shade200,
                  width: 1.5,
                ),
              ),
              child: SwitchListTile(
                secondary: CircleAvatar(
                  backgroundColor: isFamilyTreeEnabled ? Colors.green.shade50 : Colors.red.shade50,
                  child: Icon(
                    Icons.account_tree_outlined,
                    color: isFamilyTreeEnabled ? Colors.green.shade800 : Colors.red.shade800,
                  ),
                ),
                title: const Text(
                  'കുടുംബമാല / ഫാമിലി ട്രീ (Family Tree)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  isFamilyTreeEnabled
                      ? 'പ്രവർത്തനക്ഷമം (Active) - ഉപയോക്താക്കൾക്ക് പ്രവേശിക്കാം'
                      : 'ഓഫ് ചെയ്താൽ മെയിൻ ആപ്പിൽ "Coming Soon" കാണിക്കും',
                  style: TextStyle(
                    color: isFamilyTreeEnabled ? Colors.green.shade700 : Colors.red.shade700,
                    fontSize: 12,
                  ),
                ),
                value: isFamilyTreeEnabled,
                activeColor: const Color(0xFF166534),
                onChanged: (val) => _updateFeatureToggle('is_family_tree_enabled', val),
              ),
            ),
          ],
        );
      },
    );
  }
}

