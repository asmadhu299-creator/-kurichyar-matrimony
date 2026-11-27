const fs = require('fs');
const c = fs.readFileSync('lib/core/utils/mock_data.dart', 'utf8');
const lines = c.split('\n');
lines.forEach((l, idx) => {
  if (l.includes('PhotoUrl') || l.includes('photoUrl') || l.includes('getOrCreate')) {
    console.log(`Line ${idx+1}: ${l.trim()}`);
  }
});

