const fs = require('fs');
const content = fs.readFileSync('lib/features/dashboard/home_tab.dart', 'utf8');
console.log('CRLF:', content.includes('\r\n'));
console.log('LF:', content.includes('\n'));
const idx = content.indexOf('Widget _buildEventsSheet');
console.log('Found index:', idx);
if (idx !== -1) {
  console.log(JSON.stringify(content.substring(idx, idx + 200)));
}

