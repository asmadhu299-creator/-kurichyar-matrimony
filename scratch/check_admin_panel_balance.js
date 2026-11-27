const fs = require('fs');

const files = [
  'lib/features/admin/widgets/admin_feature_toggle_panel.dart',
  'lib/core/services/feature_toggle_service.dart',
  'lib/features/agent_dashboard/agent_dashboard_shell.dart',
  'lib/features/settings/settings_page.dart'
];

let allOk = true;
for (const file of files) {
  const content = fs.readFileSync(file, 'utf8');
  let openBraces = 0;
  let openParens = 0;
  let openBrackets = 0;
  
  let inString = false;
  let stringChar = '';
  let inLineComment = false;
  let inBlockComment = false;

  for (let i = 0; i < content.length; i++) {
    const ch = content[i];
    const next = content[i + 1] || '';

    if (inLineComment) {
      if (ch === '\n') inLineComment = false;
      continue;
    }
    if (inBlockComment) {
      if (ch === '*' && next === '/') {
        inBlockComment = false;
        i++;
      }
      continue;
    }
    if (inString) {
      if (ch === '\\') {
        i++;
        continue;
      }
      if (ch === stringChar) {
        inString = false;
      }
      continue;
    }

    if (ch === '/' && next === '/') {
      inLineComment = true;
      i++;
      continue;
    }
    if (ch === '/' && next === '*') {
      inBlockComment = true;
      i++;
      continue;
    }
    if (ch === '\'' || ch === '"') {
      inString = true;
      stringChar = ch;
      continue;
    }

    if (ch === '{') openBraces++;
    if (ch === '}') openBraces--;
    if (ch === '(') openParens++;
    if (ch === ')') openParens--;
    if (ch === '[') openBrackets++;
    if (ch === ']') openBrackets--;
  }

  if (openBraces !== 0 || openParens !== 0 || openBrackets !== 0) {
    console.error(`Syntax mismatch in ${file}: braces=${openBraces}, parens=${openParens}, brackets=${openBrackets}`);
    allOk = false;
  } else {
    console.log(`OK: ${file}`);
  }
}

if (allOk) {
  console.log('ALL admin feature control files passed brace/paren balance check!');
} else {
  process.exit(1);
}

