const fs = require('fs');

const modifiedFiles = [
  'lib/core/widgets/watermarked_image.dart',
  'lib/core/utils/photo_helper.dart',
  'lib/core/models/profile/user_profile_serialization.dart',
  'lib/core/models/status_post.dart',
  'lib/core/widgets/universal_profile_card.dart',
  'lib/features/auth_splash/widgets/guest_public_hub_tab.dart',
  'lib/features/public/public_hub_screen.dart',
  'lib/features/tharavadu_status/ui/screens/guest_status_page.dart',
  'lib/features/family_tree/widgets/family_tree_node_card.dart',
  'lib/features/family_tree/family_tree_node_card.dart',
  'lib/core/widgets/family_member_card.dart',
  'lib/core/widgets/person_profile_avatar.dart',
  'lib/features/profile_detail/widgets/profile_header_widget.dart',
  'lib/widgets/profile/profile_header_widget.dart',
  'lib/widgets/profile/profile_matrimony_card_widget.dart',
  'lib/features/visitors/profile_visitors_page.dart',
  'lib/features/dashboard/dashboard_shell.dart',
  'lib/features/dashboard/profile_tab.dart',
  'lib/features/clan_feed/status_widgets.dart',
  'lib/core/widgets/fullscreen_image_viewer.dart',
  'lib/widgets/tharavadu/widgets/tharavad_post_card_list.dart',
  'lib/core/models/user_profile.dart',
  'lib/models/person_model.dart',
  'lib/features/family_tree/services/family_user_data_mapper.dart',
  'lib/features/dashboard/edit_profile_state_mixin.dart',
  'lib/features/registration/registration_state_mixin.dart',
  'lib/core/services/local_cache_service.dart',
  'lib/core/utils/mock_data.dart',
  'test/photo_helper_and_profile_card_test.dart',
  'lib/core/widgets/unified_interest_button.dart',
  'lib/core/utils/gemini_helper.dart',
  'lib/core/services/rule_based_chatbot_service.dart',
  'lib/features/support/user_support_chat_screen.dart',
  'lib/widgets/support/chat_message_bubble.dart',
  'lib/core/services/direct_support_call_service.dart',
];

let allOk = true;

for (const f of modifiedFiles) {
  if (!fs.existsSync(f)) {
    console.error('File missing: ' + f);
    allOk = false;
    continue;
  }
  const code = fs.readFileSync(f, 'utf8');
  let round = 0, curly = 0, square = 0;
  let inString = false, strChar = '', inComment = false, inLineComment = false;
  
  for (let i = 0; i < code.length; i++) {
    const ch = code[i];
    const next = code[i + 1] || '';

    if (inLineComment) {
      if (ch === '\n') inLineComment = false;
      continue;
    }
    if (inComment) {
      if (ch === '*' && next === '/') {
        inComment = false;
        i++;
      }
      continue;
    }
    if (inString) {
      if (ch === '\\') {
        i++; // skip escaped char
        continue;
      }
      if (ch === strChar) {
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
      inComment = true;
      i++;
      continue;
    }

    if (ch === '"' || ch === "'") {
      inString = true;
      strChar = ch;
      continue;
    }

    if (ch === '(') round++;
    else if (ch === ')') round--;
    else if (ch === '{') curly++;
    else if (ch === '}') curly--;
    else if (ch === '[') square++;
    else if (ch === ']') square--;

    if (round < 0 || curly < 0 || square < 0) {
      console.error(`Syntax error: Negative bracket in ${f} at char ${i}: round=${round}, curly=${curly}, square=${square}`);
      allOk = false;
      break;
    }
  }

  if (round !== 0 || curly !== 0 || square !== 0) {
    console.error(`Syntax error: Unbalanced bracket in ${f}: round=${round}, curly=${curly}, square=${square}`);
    allOk = false;
  } else {
    console.log(`[OK] ${f}`);
  }
}

if (allOk) {
  console.log('\nAll 22 modified files have 100% valid bracket balance!');
} else {
  process.exit(1);
}

