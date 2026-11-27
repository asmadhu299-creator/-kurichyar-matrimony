const fs = require('fs');

const files = [
  'lib/features/family_tree/widgets/registration/family_tree_login_view.dart',
  'lib/features/family_tree/widgets/registration/family_registration_form.dart',
  'lib/features/family_tree/family_registration_screen.dart',
  'lib/features/agent_registration/widgets/agent_login_view.dart',
  'lib/features/agent_registration/agent_registration_screen.dart',
  'lib/features/auth_splash/widgets/guest_auth_bottom_sheet.dart',
  'test/agent_and_family_tree_login_options_test.dart'
];

let hasErrors = false;

files.forEach(file => {
  if (!fs.existsSync(file)) {
    console.error(`File NOT FOUND: ${file}`);
    hasErrors = true;
    return;
  }
  const content = fs.readFileSync(file, 'utf8');
  let round = 0, curly = 0, square = 0;
  let inString = false, strChar = '', inComment = false, inLineComment = false;

  for (let i = 0; i < content.length; i++) {
    const c = content[i];
    const next = content[i + 1];

    if (inLineComment) {
      if (c === '\n') inLineComment = false;
      continue;
    }
    if (inComment) {
      if (c === '*' && next === '/') {
        inComment = false;
        i++;
      }
      continue;
    }
    if (inString) {
      if (c === '\\') {
        i++;
        continue;
      }
      if (c === strChar) {
        inString = false;
      }
      continue;
    }

    if (c === '/' && next === '/') {
      inLineComment = true;
      i++;
      continue;
    }
    if (c === '/' && next === '*') {
      inComment = true;
      i++;
      continue;
    }
    if (c === '"' || c === "'") {
      inString = true;
      strChar = c;
      continue;
    }

    if (c === '(') round++;
    else if (c === ')') round--;
    else if (c === '{') curly++;
    else if (c === '}') curly--;
    else if (c === '[') square++;
    else if (c === ']') square--;

    if (round < 0 || curly < 0 || square < 0) {
      console.error(`Negative balance in ${file} at ${i}: round=${round}, curly=${curly}, square=${square}`);
      hasErrors = true;
      break;
    }
  }

  if (round !== 0 || curly !== 0 || square !== 0) {
    console.error(`Unbalanced at end of ${file}: round=${round}, curly=${curly}, square=${square}`);
    hasErrors = true;
  } else {
    console.log(`PASSED: ${file}`);
  }
});

if (hasErrors) process.exit(1);
