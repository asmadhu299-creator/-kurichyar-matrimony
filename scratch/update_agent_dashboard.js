const fs = require('fs');
let content = fs.readFileSync('lib/features/agent_dashboard/agent_dashboard_shell.dart', 'utf8');

const nl = '\r\n';

// 1. Add import
if (!content.includes('admin_feature_toggle_panel.dart')) {
  content = content.replace(
    `import '../../core/config/admin_config.dart';` + nl,
    `import '../../core/config/admin_config.dart';` + nl + `import '../admin/widgets/admin_feature_toggle_panel.dart';` + nl
  );
}

// 2. Add AppBar action button for Admin
const appbarActionsTarget = `        actions: [` + nl + `          IconButton(`;
const appbarActionsReplacement = `        actions: [` + nl +
`          if (isAdmin)` + nl +
`            IconButton(` + nl +
`              icon: const Icon(Icons.tune),` + nl +
`              tooltip: 'ആപ്പ് ഫീച്ചർ കൺട്രോൾ (Feature Controls)',` + nl +
`              onPressed: () => AdminFeatureTogglePanel.showAsBottomSheet(context),` + nl +
`            ),` + nl +
`          IconButton(`;

content = content.replace(appbarActionsTarget, appbarActionsReplacement);

// 3. Add button in _buildAgentProfileTab
const profileBtnTarget = `            const SizedBox(height: 16),` + nl +
`            ElevatedButton.icon(` + nl +
`              onPressed: () {` + nl +
`                Navigator.push(` + nl +
`                  context,` + nl +
`                  MaterialPageRoute(` + nl +
`                    builder: (context) => const AgentQrScannerScreen(),`;

const profileBtnReplacement = `            if (isAdmin) ...[` + nl +
`              const SizedBox(height: 16),` + nl +
`              ElevatedButton.icon(` + nl +
`                onPressed: () => AdminFeatureTogglePanel.openScreen(context),` + nl +
`                icon: const Icon(Icons.tune),` + nl +
`                label: const Text('ആപ്പ് ഫീച്ചർ കൺട്രോൾ (App Feature Controls)'),` + nl +
`                style: ElevatedButton.styleFrom(` + nl +
`                  backgroundColor: const Color(0xFF000080),` + nl +
`                  foregroundColor: Colors.white,` + nl +
`                  minimumSize: const Size(double.infinity, 50),` + nl +
`                ),` + nl +
`              ),` + nl +
`            ],` + nl +
profileBtnTarget;

content = content.replace(profileBtnTarget, profileBtnReplacement);

fs.writeFileSync('lib/features/agent_dashboard/agent_dashboard_shell.dart', content, 'utf8');
console.log('Successfully updated agent_dashboard_shell.dart');

