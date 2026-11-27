const fs = require('fs');
const path = require('path');

function checkFile(file) {
  const content = fs.readFileSync(file, 'utf8');
  const lines = content.split('\n');
  const body = lines.filter(l => !l.trim().startsWith('import ')).join('\n');
  
  lines.forEach((l, idx) => {
    const trimmed = l.trim();
    if (trimmed.startsWith('import ')) {
      const match = trimmed.match(/^import\s+['"]([^'"]+)['"];$/);
      if (match) {
        const imp = match[1];
        if (imp.startsWith('package:flutter/') || imp.startsWith('dart:')) {
          return;
        }
        const fullImpPath = path.resolve(path.dirname(file), imp);
        if (fs.existsSync(fullImpPath)) {
          const impContent = fs.readFileSync(fullImpPath, 'utf8');
          // find exported or declared top-level names: class, enum, mixin, const, function, typedef
          const decls = [];
          const declRegex = /(?:class|enum|mixin|typedef)\s+([A-Za-z0-9_]+)/g;
          let m;
          while ((m = declRegex.exec(impContent)) !== null) {
            decls.push(m[1]);
          }
          const topFuncRegex = /(?:void|Future<[^>]+>|String|int|bool|Widget)\s+([a-zA-Z0-9_]+)\s*\(/g;
          while ((m = topFuncRegex.exec(impContent)) !== null) {
            decls.push(m[1]);
          }
          const isUsed = decls.some(d => body.includes(d));
          if (!isUsed && decls.length > 0) {
            console.log(`[UNUSED] ${file}:${idx + 1} -> ${imp} (exports: ${decls.slice(0, 3).join(', ')})`);
          }
        }
      }
    }
  });
}

checkFile('lib/features/public/public_hub_screen.dart');
checkFile('lib/features/auth_splash/widgets/guest_public_hub_tab.dart');

