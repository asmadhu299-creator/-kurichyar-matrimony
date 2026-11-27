const fs = require('fs');
const content = fs.readFileSync('lib/core/services/tharavadu_chat_matching_service.dart', 'utf8');
const lines = content.split('\n');
lines.forEach((line, idx) => {
  if (line.includes('getCommunityPortraitFallback') || line.includes('unsplash') || line.includes('dummy')) {
    console.log(`${idx + 1}: ${line.trim()}`);
  }
});

