const fs = require('fs');
let content = fs.readFileSync('lib/features/settings/settings_page.dart', 'utf8');

const isCRLF = content.includes('\r\n');
const nl = isCRLF ? '\r\n' : '\n';

const target = `        builder: (context, child) {` + nl +
`          final mockData = MockData();` + nl +
`          return ListView(`;

const replacement = `        builder: (context, child) {` + nl +
`          final mockData = MockData();` + nl +
`          final currentUser = mockData.currentUser;` + nl +
`          final bool isAdmin = currentUser?.isAdmin == true ||` + nl +
`              currentUser?.role == 'admin' ||` + nl +
`              currentUser?.role == 'super_admin' ||` + nl +
`              AdminConfig.isSuperAdmin(` + nl +
`                phone: currentUser?.guardianPhone ?? currentUser?.publicDisplayNumber,` + nl +
`                email: currentUser?.email,` + nl +
`              );` + nl +
`          return ListView(`;

if (!content.includes(target)) {
  console.error('Target not found in settings_page.dart');
  process.exit(1);
}

content = content.replace(target, replacement);
fs.writeFileSync('lib/features/settings/settings_page.dart', content, 'utf8');
console.log('Fixed isAdmin in settings_page.dart');

