const fs = require('fs');
const content = fs.readFileSync('lib/core/widgets/sponsored_banner_card.dart', 'utf8');
const lines = content.split('\n');
lines.forEach((line, idx) => {
  if (line.includes('FirebaseFirestore') || line.includes('Stream') || line.includes('collection')) {
    console.log(`${idx + 1}: ${line.trim()}`);
  }
});

