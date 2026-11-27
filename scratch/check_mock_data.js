const fs = require('fs');
const content = fs.readFileSync('lib/core/utils/mock_data.dart', 'utf8');
const lines = content.split('\n');
lines.forEach((line, idx) => {
  if (line.includes('UserProfile(') || /sample/i.test(line) || /dummy/i.test(line) || /unsplash/i.test(line)) {
    console.log((idx+1) + ': ' + line.trim());
  }
});

