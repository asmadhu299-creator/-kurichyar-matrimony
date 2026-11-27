const fs = require('fs');
const content = fs.readFileSync('lib/features/settings/settings_page.dart', 'utf8');
const lines = content.split('\n');
lines.forEach((line, idx) => {
  if (line.includes('isAdmin')) {
    console.log(`${idx + 1}: ${line}`);
  }
});

