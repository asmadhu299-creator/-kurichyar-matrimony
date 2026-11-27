const fs = require('fs');
const path = require('path');

function walk(dir) {
  let res = [];
  for (const f of fs.readdirSync(dir)) {
    const p = path.join(dir, f);
    if (fs.statSync(p).isDirectory()) {
      res.push(...walk(p));
    } else if (f.endsWith('.dart')) {
      res.push(p);
    }
  }
  return res;
}

const files = walk('lib');
const keyMatches = new Set();
const regex = /['"]([a-zA-Z0-9_]*(?:photo|image|avatar|pic|img)[a-zA-Z0-9_]*)['"]\s*:/gi;

for (const f of files) {
  const c = fs.readFileSync(f, 'utf8');
  let m;
  while ((m = regex.exec(c)) !== null) {
    keyMatches.add(m[1]);
  }
}

console.log(JSON.stringify(Array.from(keyMatches).sort(), null, 2));

