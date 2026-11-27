const fs = require('fs');
let content = fs.readFileSync('lib/features/settings/settings_page.dart', 'utf8');

const isCRLF = content.includes('\r\n');
const nl = isCRLF ? '\r\n' : '\n';

// 1. Add imports if not present
if (!content.includes('admin_feature_toggle_panel.dart')) {
  content = content.replace(
    `import '../auth_splash/guest_page.dart';` + nl,
    `import '../auth_splash/guest_page.dart';` + nl +
    `import '../../core/config/admin_config.dart';` + nl +
    `import '../admin/widgets/admin_feature_toggle_panel.dart';` + nl
  );
}

// 2. Add isAdmin computation in build()
const buildHeaderTarget = `  @override` + nl + `  Widget build(BuildContext context) {` + nl + `    final mockData = MockData();`;
const buildHeaderReplacement = `  @override` + nl + `  Widget build(BuildContext context) {` + nl +
`    final mockData = MockData();` + nl +
`    final currentUser = mockData.currentUser;` + nl +
`    final bool isAdmin = currentUser?.isAdmin == true ||` + nl +
`        currentUser?.role == 'admin' ||` + nl +
`        currentUser?.role == 'super_admin' ||` + nl +
`        AdminConfig.isSuperAdmin(` + nl +
`          phone: currentUser?.guardianPhone ?? currentUser?.publicDisplayNumber,` + nl +
`          email: currentUser?.email,` + nl +
`        );`;

content = content.replace(buildHeaderTarget, buildHeaderReplacement);

// 3. Add tile in ListView right after App Language tile
const languageTileEnd = `              const Divider(height: 1, indent: 64),` + nl + `              ListTile(` + nl + `                leading: _buildLeadingIcon(` + nl + `                  Icons.notifications_active_outlined,`;
const adminTile = `              if (isAdmin) ...[` + nl +
`                const Divider(height: 1, indent: 64),` + nl +
`                ListTile(` + nl +
`                  leading: _buildLeadingIcon(` + nl +
`                    Icons.tune,` + nl +
`                    color: Colors.blue.shade900,` + nl +
`                    bgColor: Colors.blue.shade50,` + nl +
`                  ),` + nl +
`                  title: const Text(` + nl +
`                    'ആപ്പ് ഫീച്ചർ കൺട്രോൾ (Feature Controls)',` + nl +
`                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),` + nl +
`                  ),` + nl +
`                  subtitle: const Text(` + nl +
`                    'ഏജന്റ്, ഫാമിലി ട്രീ ഫീച്ചറുകൾ ഓൺ/ഓഫ് ചെയ്യുക',` + nl +
`                    style: TextStyle(fontSize: 12),` + nl +
`                  ),` + nl +
`                  trailing: const Icon(Icons.chevron_right, color: Colors.grey),` + nl +
`                  onTap: () => AdminFeatureTogglePanel.openScreen(context),` + nl +
`                ),` + nl +
`              ],` + nl +
languageTileEnd;

content = content.replace(languageTileEnd, adminTile);

fs.writeFileSync('lib/features/settings/settings_page.dart', content, 'utf8');
console.log('Successfully updated settings_page.dart');

