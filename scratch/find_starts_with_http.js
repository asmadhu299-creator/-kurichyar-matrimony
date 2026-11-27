const fs = require('fs');
const path = require('path');

function search(dir) {
  for (const f of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, f.name);
    if (f.isDirectory()) {
      if (f.name !== '.git' && f.name !== 'build' && f.name !== '.dart_tool') search(full);
    } else if (f.name.endsWith('.dart')) {
      const c = fs.readFileSync(full, 'utf8');
      const lines = c.split('\n');
      lines.forEach((l, i) => {
        if (l.includes(".startsWith('http") || l.includes('.startsWith("http')) {
          if (l.includes('photo') || l.includes('image') || l.includes('avatar') || l.includes('media') || l.includes('Url') || l.includes('url')) {
            console.log(full + ':' + (i+1) + ': ' + l.trim());
          }
        }
      });
    }
  }
}
search('lib');

