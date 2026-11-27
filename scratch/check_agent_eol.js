const fs = require('fs');
const content = fs.readFileSync('lib/features/agent_dashboard/agent_dashboard_shell.dart', 'utf8');
console.log('CRLF:', content.includes('\r\n'));

