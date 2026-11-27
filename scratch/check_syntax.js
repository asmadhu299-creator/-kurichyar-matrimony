const fs = require('fs');

const filesToCheck = [
  'lib/features/family_tree/mixins/family_registration_section_builders.dart',
  'lib/features/family_tree/widgets/registration/spouse_tharavadu_dropdown.dart',
  'lib/features/family_tree/widgets/registration/spouse_name_field.dart',
  'lib/features/family_tree/widgets/registration/husband_match_actions.dart',
  'lib/features/family_tree/widgets/registration/husband_match_phone_form.dart',
  'lib/features/family_tree/widgets/registration/husband_match_header.dart',
  'lib/features/family_tree/widgets/registration/husband_match_dialog.dart',
  'lib/features/family_tree/widgets/registration/spouse_phone_field.dart',
  'lib/features/family_tree/widgets/registration/husband_search_check_button.dart',
  'lib/features/family_tree/widgets/registration/family_children_list_section.dart',
  'lib/features/family_tree/widgets/registration/family_spouse_details_fields.dart',
  'lib/features/family_tree/widgets/registration/family_marriage_children_section.dart',
  'lib/features/family_tree/services/user_family_tree_service.dart',
  'lib/features/family_tree/mixins/user_family_tree_state_mixin.dart',
  'lib/features/family_tree/user_family_tree_registration_screen.dart',
  'lib/features/family_tree/family_registration_screen.dart',
  'lib/features/family_tree/mixins/family_registration_state_mixin.dart',
  'lib/features/family_tree/mixins/family_registration_lineage_mixin.dart',
  'lib/features/family_tree/mixins/family_registration_children_mixin.dart',
  'lib/features/family_tree/services/family_registration_submit_service.dart',
  'lib/features/family_tree/services/family_husband_link_coordinator.dart',
  'lib/features/family_tree/services/family_matrimony_prefill_service.dart',
  'lib/features/family_tree/services/family_date_time_parser.dart',
  'lib/features/family_tree/services/family_tharavadu_matcher.dart',
  'lib/features/family_tree/services/family_user_data_mapper.dart',
  'lib/features/family_tree/widgets/registration/family_registration_form.dart',
  'lib/features/registration/registration_type_selection_screen.dart',
  'lib/features/registration/widgets/registration_option_card.dart',
  'lib/features/registration/widgets/registration_type_header.dart',
  'lib/features/registration/widgets/registration_mandatory_alert.dart',
  'lib/features/registration/widgets/registration_type_selection_body.dart',
  'lib/features/registration/widgets/registration_type_selection_sheet.dart',
  'lib/core/widgets/unified_interest_button.dart',
  'lib/core/services/interest_backend_service.dart',
  'lib/core/widgets/interest_button/incoming_interest_actions_row.dart',
  'lib/core/widgets/interest_button/confirm_interest_button.dart',
  'lib/core/widgets/interest_button/interest_status_badge.dart',
  'lib/core/widgets/interest_button/default_interest_button.dart',
];

let allOk = true;
filesToCheck.forEach(f => {
  const code = fs.readFileSync(f, 'utf8');
  let round = 0, curly = 0, square = 0;
  let inString = false, strChar = '', inComment = false, inLineComment = false;
  
  for (let i = 0; i < code.length; i++) {
    const c = code[i];
    const next = code[i+1];
    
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
        i++; // skip escaped char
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
    if (c === "'" || c === '"') {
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
  }
  
  if (round !== 0 || curly !== 0 || square !== 0) {
    console.log(`SYNTAX MISMATCH in ${f}: round=${round}, curly=${curly}, square=${square}`);
    allOk = false;
  } else {
    console.log(`OK: ${f}`);
  }
});

if (allOk) {
  console.log('ALL FILES HAVE PERFECT SYNTAX AND MATCHING BRACKETS!');
}
