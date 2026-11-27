const fs = require('fs');
const content = fs.readFileSync('lib/features/agent_dashboard/agent_dashboard_shell.dart', 'utf8');
const lines = content.split('\n');
console.log('Total lines:', lines.length);
lines.forEach((line, idx) => {
  if (line.includes('isAdmin') || line.includes('AdminFeatureTogglePanel')) {
    console.log(`${idx + 1}: ${line.trim()}`);
  }
});

