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
const forbiddenPatterns = [
  { name: 'Unsplash URL', regex: /unsplash\.com/i },
  { name: 'sampleCommunityFeed', regex: /sampleCommunityFeed/ },
  { name: 'sample_post_1', regex: /sample_post_1/ },
  { name: 'sample_post_2', regex: /sample_post_2/ },
  { name: 'sample_post_3', regex: /sample_post_3/ },
  { name: 'sample_post_4', regex: /sample_post_4/ },
  { name: '_loadSampleStatuses', regex: /_loadSampleStatuses/ },
  { name: '_getSampleActiveStories', regex: /_getSampleActiveStories/ },
  { name: 'story_sample_1', regex: /story_sample_1/ },
  { name: 'story_sample_2', regex: /story_sample_2/ },
  { name: 'mock_match_', regex: /mock_match_/ },
  { name: 'സുരേഷ് പി. test card', regex: /സുരേഷ് പി\./ },
  { name: 'അനഘ കുറിച്ച്യർ fake post', regex: /അനഘ കുറിച്ച്യർ/ },
  { name: 'അംഗം $pid dummy profile', regex: /അംഗം \$pid/ },
];

let violations = [];

for (const file of libFiles) {
  const content = fs.readFileSync(file, 'utf8');
  for (const p of forbiddenPatterns) {
    if (p.regex.test(content)) {
      violations.push({ file, violation: p.name });
    }
  }
}

console.log('----------------------------------------------------');
console.log('   VERIFY NO DUMMY DATA & TEST PROFILES IN LIB/     ');
console.log('----------------------------------------------------');

if (violations.length === 0) {
  console.log('SUCCESS: All dummy data, mock feeds, sample stories,');
  console.log('and Unsplash stock portraits have been completely purged!');
  console.log(`Audited ${libFiles.length} Dart files in lib/.`);
} else {
  console.error(`FAILED: Found ${violations.length} violations:`);
  violations.forEach(v => console.error(`  - ${v.file}: ${v.violation}`));
  process.exit(1);
}

