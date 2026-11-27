const fs = require('fs');
const c = fs.readFileSync('lib/features/public/public_hub_screen.dart', 'utf8');
const lines = c.split('\n');
lines.forEach((l, idx) => {
  if (l.includes('NetworkImage') || l.includes('Image.network') || l.includes('CircleAvatar') || l.includes('WatermarkedImage')) {
    console.log(`Line ${idx+1}: ${l.trim()}`);
  }
});

