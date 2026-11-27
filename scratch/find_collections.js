const fs = require('fs');
const path = require('path');

const collections = new Set();
const pattern = /\.collection\(['"]([^'"]+)['"]\)/g;

function walk(dir) {
  const entries = fs.readdirSync(dir, { withFileTypes: true });
  for (const entry of entries) {
    const fullPath = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      walk(fullPath);
    } else if (entry.isFile() && entry.name.endsWith('.dart')) {
      const content = fs.readFileSync(fullPath, 'utf8');
      let match;
      while ((match = pattern.exec(content)) !== null) {
        collections.add(match[1]);
      }
    }
  }
}

walk(path.join(__dirname, '..', 'lib'));

console.log(`Total discovered collections: ${collections.size}`);
for (const c of Array.from(collections).sort()) {
  console.log(` - ${c}`);
}
