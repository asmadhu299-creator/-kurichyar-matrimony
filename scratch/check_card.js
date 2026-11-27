const fs = require('fs');
const content = fs.readFileSync('lib/core/widgets/universal_profile_card.dart', 'utf8');
const lines = content.split('\n');
lines.forEach((line, idx) => {
  if (line.includes('getCommunityPortraitFallback') || line.includes('unsplash')) {
    console.log(`${idx + 1}: ${line.trim()}`);
  }
});

