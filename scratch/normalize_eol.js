const fs = require('fs');
const target = process.argv[2] || 'lib/core/utils/mock_data.dart';
let s = fs.readFileSync(target, 'utf8');
s = s.replace(/\r\n/g, '\n');
fs.writeFileSync(target, s, 'utf8');
console.log('Normalized line endings to LF for: ' + target);
