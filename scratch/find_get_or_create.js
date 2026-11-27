const fs = require('fs');
const path = require('path');

function searchWord(dir, word) {
  const list = fs.readdirSync(dir);
  for (const f of list) {
    const full = path.join(dir, f);
    if (fs.statSync(full).isDirectory()) {
      if (f !== 'build' && f !== '.git' && f !== '.dart_tool') searchWord(full, word);
    } else if (f.endsWith('.dart')) {
      const c = fs.readFileSync(full, 'utf8');
      if (c.includes(word)) {
        console.log(`Found "${word}" in:`, full);
        const lines = c.split('\n');
        lines.forEach((l, idx) => {
          if (l.includes(word)) {
            console.log(`  Line ${idx+1}: ${l.trim()}`);
          }
        });
      }
    }
  }
}

searchWord('./lib', 'getOrCreatePhotoUrl');
searchWord('./lib', 'getOrCreatePhoto');
searchWord('./lib', 'photoUrl');

