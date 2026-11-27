const fs = require('fs');
const path = require('path');

function searchAll(dir) {
  const list = fs.readdirSync(dir);
  for (const f of list) {
    const full = path.join(dir, f);
    if (fs.statSync(full).isDirectory()) {
      if (f !== 'build' && f !== '.git' && f !== '.dart_tool') searchAll(full);
    } else if (f.endsWith('.dart')) {
      const c = fs.readFileSync(full, 'utf8');
      if (c.includes('getOrCreatePhotoUrl')) {
        console.log(`Found "getOrCreatePhotoUrl" in:`, full);
        c.split('\n').forEach((line, idx) => {
          if (line.includes('getOrCreatePhotoUrl')) {
            console.log(`  Line ${idx+1}: ${line.trim()}`);
          }
        });
      }
    }
  }
}

searchAll('./lib');
searchAll('./test');

