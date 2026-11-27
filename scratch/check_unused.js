const fs = require('fs');
const path = require('path');

function getTopLevelSymbols(filePath) {
  if (!fs.existsSync(filePath)) return [];
  const content = fs.readFileSync(filePath, 'utf8');
  const symbols = [];

  // class, enum, mixin, typedef, extension
  const matches = content.matchAll(/(?:class|enum|mixin|typedef|extension)\s+([A-Za-z0-9_]+)/g);
  for (const m of matches) {
    symbols.push(m[1]);
  }

  // top-level functions (at beginning of line)
  const funcs = content.matchAll(/^[a-zA-Z0-9_<>, ?]+\s+([a-zA-Z0-9_]+)\s*\(/gm);
  for (const m of funcs) {
    if (m[1] && !['class', 'mixin', 'enum', 'typedef', 'extension', 'if', 'for', 'switch', 'while'].includes(m[1])) {
      symbols.push(m[1]);
    }
  }

  return symbols;
}

function checkFile(f) {
  const content = fs.readFileSync(f, 'utf8');
  const lines = content.split('\n');
  const importLines = [];
  lines.forEach((l, idx) => {
    const match = l.match(/^\s*import\s+['"]([^'"]+)['"]/);
    if (match) {
      importLines.push({ line: l, path: match[1], idx: idx + 1 });
    }
  });

  for (const imp of importLines) {
    if (imp.path.startsWith('dart:')) continue;
    let targetPath;
    if (imp.path.startsWith('package:kurichiyar_matrimony/')) {
      targetPath = path.normalize('lib/' + imp.path.replace('package:kurichiyar_matrimony/', ''));
    } else if (imp.path.startsWith('package:')) {
      continue;
    } else {
      targetPath = path.normalize(path.join(path.dirname(f), imp.path));
    }

    if (fs.existsSync(targetPath)) {
      const symbols = getTopLevelSymbols(targetPath);
      // Rest of content excluding all import lines
      const codeLines = lines.filter(l => !l.trim().startsWith('import ')).join('\n');
      
      const isUsed = symbols.some(s => {
        if (!s || s.length < 2) return false;
        const re = new RegExp('\\b' + s + '\\b');
        return re.test(codeLines);
      });

      if (!isUsed) {
        console.log(`${f}:${imp.idx} UNUSED: ${imp.path} (Symbols in target: ${symbols.join(', ')})`);
      }
    }
  }
}

// Check all files in lib/
function walk(dir) {
  for (const f of fs.readdirSync(dir)) {
    const full = path.join(dir, f);
    if (fs.statSync(full).isDirectory()) {
      if (f !== '.git' && f !== '.dart_tool' && f !== 'build') walk(full);
    } else if (f.endsWith('.dart')) {
      checkFile(full);
    }
  }
}

walk('lib');
