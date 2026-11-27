const fs = require('fs');

const files = [
  'lib/core/widgets/auth_wrapper.dart',
  'lib/core/widgets/auth_flow_wrapper.dart',
  'lib/features/auth/login_page.dart',
  'lib/core/services/registration_route_helper.dart',
  'lib/core/widgets/permission_router.dart',
  'lib/features/auth_splash/guest_page.dart',
  'lib/features/auth_splash/widgets/guest_public_hub_tab.dart',
  'lib/features/agent_registration/agent_registration_screen.dart',
  'lib/features/agent_registration/widgets/agent_login_view.dart',
  'lib/features/family_tree/services/family_registration_submit_service.dart',
  'lib/features/family_tree/services/family_user_data_mapper.dart',
  'lib/features/family_tree/controllers/family_tree_controller.dart'
];

let allOk = true;

for (const file of files) {
  if (!fs.existsSync(file)) {
    console.error('File not found:', file);
    allOk = false;
    continue;
  }
  const content = fs.readFileSync(file, 'utf8');
  let openBraces = 0;
  let openParens = 0;
  let openBrackets = 0;
  let inString = false;
  let stringChar = '';
  let isEscaped = false;

  for (let i = 0; i < content.length; i++) {
    const ch = content[i];
    if (inString) {
      if (isEscaped) {
        isEscaped = false;
      } else if (ch === '\\') {
        isEscaped = true;
      } else if (ch === stringChar) {
        inString = false;
      }
    } else {
      if (ch === '"' || ch === "'") {
        inString = true;
        stringChar = ch;
      } else if (ch === '{') openBraces++;
      else if (ch === '}') openBraces--;
      else if (ch === '(') openParens++;
      else if (ch === ')') openParens--;
      else if (ch === '[') openBrackets++;
      else if (ch === ']') openBrackets--;
    }
  }

  if (openBraces !== 0 || openParens !== 0 || openBrackets !== 0) {
    console.error(`Balance mismatch in ${file}: braces=${openBraces}, parens=${openParens}, brackets=${openBrackets}`);
    allOk = false;
  } else {
    console.log(`OK: ${file}`);
  }
}

if (!allOk) {
  process.exit(1);
} else {
  console.log('All files syntax balance passed!');
}
