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
const findings = [];

const patterns = [
  { name: 'MockData', regex: /MockData/i },
  { name: 'unsplash', regex: /unsplash\.com/i },
  { name: 'sampleCommunityFeed', regex: /sampleCommunityFeed/i },
  { name: 'sample_post', regex: /sample_post/i },
  { name: '_loadSample', regex: /_loadSample/i },
  { name: 'seedElection', regex: /seedElection/i },
  { name: 'dummy', regex: /dummy/i }
];

for (const f of libFiles) {
  const content = fs.readFileSync(f, 'utf8');
  const matched = [];
  for (const p of patterns) {
    if (p.regex.test(content)) {
      matched.push(p.name);
    }
  }
  if (matched.length > 0) {
    findings.push({ file: f, matched });
  }
}

console.log(`Found matches in ${findings.length} files:`);
findings.forEach(x => console.log(`${x.file} -> [${x.matched.join(', ')}]`));

