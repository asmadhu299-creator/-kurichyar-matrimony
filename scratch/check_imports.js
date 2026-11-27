const fs = require('fs');
const path = require('path');

function getFiles(dir) {
  let results = [];
  const list = fs.readdirSync(dir);
  list.forEach(file => {
    const filePath = path.join(dir, file);
    const stat = fs.statSync(filePath);
    if (stat && stat.isDirectory()) {
      results = results.concat(getFiles(filePath));
    } else if (filePath.endsWith('.dart')) {
      results.push(filePath);
    }
  });
  return results;
}

const allFiles = getFiles('lib');

let errorCount = 0;
allFiles.forEach(f => {
  const content = fs.readFileSync(f, 'utf8');
  const lines = content.split('\n');
  lines.forEach((line, idx) => {
    const impMatch = line.match(/^\s*import\s+['"]([^'"]+)['"];/);
    if (impMatch) {
      const imp = impMatch[1];
      if (!imp.startsWith('package:') && !imp.startsWith('dart:')) {
        const resolved = path.resolve(path.dirname(f), imp);
        if (!fs.existsSync(resolved)) {
          console.log(`BROKEN RELATIVE in ${f}:${idx + 1} -> ${imp}`);
          errorCount++;
        }
      } else if (imp.startsWith('package:kurichiyar_matrimony/')) {
        const sub = imp.replace('package:kurichiyar_matrimony/', 'lib/');
        const resolved = path.resolve(sub);
        if (!fs.existsSync(resolved)) {
          console.log(`BROKEN PACKAGE in ${f}:${idx + 1} -> ${imp}`);
          errorCount++;
        }
      }
    }
  });
});

console.log(`Total files checked across entire lib/: ${allFiles.length}, Broken imports: ${errorCount}`);
