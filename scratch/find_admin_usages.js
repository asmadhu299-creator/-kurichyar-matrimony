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
for (const f of libFiles) {
  const content = fs.readFileSync(f, 'utf8');
  if (content.includes('AdminConfig') || content.includes('admin_settings') || content.includes('/admin') || content.includes('AdminFeatureTogglePanel') || content.includes('admin_panel')) {
    console.log(f);
  }
}

