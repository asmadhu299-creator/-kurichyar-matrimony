const fs = require('fs');
const path = require('path');

const storagePatterns = [
  /ref\(['"]([^'"]+)['"]\)/g,
  /child\(['"]([^'"]+)['"]\)/g
];

const paths = new Set();

function walk(dir) {
  const entries = fs.readdirSync(dir, { withFileTypes: true });
  for (const entry of entries) {
    const fullPath = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      walk(fullPath);
    } else if (entry.isFile() && entry.name.endsWith('.dart')) {
      const content = fs.readFileSync(fullPath, 'utf8');
      if (content.includes('FirebaseStorage') || content.includes('storage')) {
        for (const pattern of storagePatterns) {
          let m;
          while ((m = pattern.exec(content)) !== null) {
            paths.add(m[1]);
          }
        }
      }
    }
  }
}

walk(path.join(__dirname, '..', 'lib'));

console.log('Discovered storage paths:');
for (const p of Array.from(paths).sort()) {
  console.log(` - ${p}`);
}
