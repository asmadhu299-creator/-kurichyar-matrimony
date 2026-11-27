const fs = require('fs');
const path = require('path');

function walk(dir, fileList = []) {
  const files = fs.readdirSync(dir, { withFileTypes: true });
  for (const file of files) {
    const fullPath = path.join(dir, file.name);
    if (file.isDirectory()) {
      if (file.name !== '.git' && file.name !== 'build' && file.name !== '.dart_tool') {
        walk(fullPath, fileList);
      }
    } else if (file.name.endsWith('.dart')) {
      fileList.push(fullPath);
    }
  }
  return fileList;
}

const libFiles = walk('lib');
const suspicious = [];

for (const f of libFiles) {
  const content = fs.readFileSync(f, 'utf8');
  const lines = content.split('\n');
  lines.forEach((line, idx) => {
    if (
      line.includes('sample_') ||
      line.includes('mock_') ||
      line.includes('fake_') ||
      line.includes('test_user') ||
      line.includes('dummy_') ||
      line.includes('dummyProfile') ||
      line.includes('testProfile') ||
      line.includes('sampleProfile')
    ) {
      suspicious.push({ file: f, line: idx + 1, text: line.trim() });
    }
  });
}

console.log(`Found ${suspicious.length} occurrences in lib:`);
suspicious.forEach(s => console.log(`${s.file}:${s.line} -> ${s.text}`));

