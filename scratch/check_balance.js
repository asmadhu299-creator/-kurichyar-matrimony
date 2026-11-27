const fs = require('fs');

const changedFiles = [
  'lib/features/auth_splash/widgets/guest_public_hub_tab.dart',
  'lib/features/public/public_hub_screen.dart',
  'lib/features/tharavadu_status/ui/screens/guest_status_page.dart',
  'lib/features/dashboard/home_tab.dart',
  'lib/features/settings/guest_settings_screen.dart',
  'lib/core/services/tharavadu_election_service.dart',
  'lib/core/services/community_service.dart',
  'lib/core/services/tharavadu_stories_service.dart',
  'lib/core/services/tharavadu_chat_matching_service.dart',
  'lib/core/utils/photo_helper.dart',
  'lib/core/widgets/person_profile_avatar.dart',
  'lib/core/widgets/universal_profile_card.dart',
  'lib/core/models/profile/user_profile_serialization.dart',
  'lib/core/models/user_profile.dart',
  'lib/core/utils/mock_data.dart',
  'lib/core/widgets/sponsored_banner_card.dart'
];

let allOk = true;
for (const file of changedFiles) {
  const content = fs.readFileSync(file, 'utf8');
  let openBraces = 0;
  let openParens = 0;
  let openBrackets = 0;
  
  // Basic brace/paren balancer (ignoring strings/comments approximately)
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
        i++; // skip escaped char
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
  console.log('ALL files passed brace/paren balance check!');
} else {
  process.exit(1);
}

